import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/data/backup_controller.dart';
import 'package:personal_accounts/data/backup_service.dart';
import 'package:personal_accounts/data/card_repository.dart';
import 'package:personal_accounts/data/database/app_database.dart';
import 'package:personal_accounts/data/ledger_repository.dart';
import 'package:personal_accounts/data/models/enums.dart';
import 'package:personal_accounts/data/settings_repository.dart';
import 'package:personal_accounts/data/sync/auto_sync.dart';
import 'package:personal_accounts/data/sync/backup_remote.dart';
import 'package:personal_accounts/data/sync/sync_status.dart';

/// End-to-end scenarios of the automatic Google Drive backup, with a real
/// database file per "phone" and a simulated Drive that can go offline or
/// hold a damaged copy: first connection, new entries, edits, voids, no
/// internet, app killed, reinstall + automatic restore, damaged newest copy.

class FakeDrive implements BackupRemote {
  FakeDrive(this.dir);
  final Directory dir;
  bool online = true;
  final _files = <String, RemoteBackup>{};
  int _next = 0;
  int uploads = 0;

  void _network() {
    if (!online) throw const SocketException('no internet');
  }

  List<RemoteBackup> get copies => restoreOrder(_files.values.toList());

  @override
  Future<List<RemoteBackup>> list() async {
    _network();
    return _files.values.toList();
  }

  @override
  Future<void> upload(
    File file, {
    required String name,
    required Map<String, String> properties,
  }) async {
    _network();
    final id = 'f${++_next}';
    await file.copy('${dir.path}/$id');
    uploads++;
    _files[id] = RemoteBackup(
      id: id,
      name: name,
      generation: int.tryParse(properties['gen'] ?? ''),
      sha256: properties['sha256'],
      rows: int.tryParse(properties['rows'] ?? ''),
      day: properties['day'],
      modified: DateTime.now(),
    );
  }

  @override
  Future<void> download(String id, File destination) async {
    _network();
    await File('${dir.path}/$id').copy(destination.path);
  }

  @override
  Future<void> delete(String id) async {
    _network();
    _files.remove(id);
    final f = File('${dir.path}/$id');
    if (f.existsSync()) f.deleteSync();
  }

  /// Simulates a damaged copy in Drive.
  void corrupt(String id) =>
      File('${dir.path}/$id').writeAsBytesSync(List.filled(8192, 7));
}

class FakeService extends BackupService {
  FakeService(this.drive);
  final FakeDrive drive;

  @override
  Future<BackupRemote?> remote({
    required bool interactive,
    String? ownerId,
  }) async =>
      drive;

  @override
  Future<void> signOut() async {}
}

/// One phone: a database file that survives "closing the app".
class Phone {
  Phone(this.dir, this.service) {
    _open();
  }
  final Directory dir;
  final FakeService service;
  late AppDatabase db;
  late BackupController controller;
  final restoringEvents = <bool>[];

  File get file => File('${dir.path}/accounts.sqlite');
  LedgerRepository get ledger => LedgerRepository(db);

  void _open() {
    db = AppDatabase(NativeDatabase(file));
    controller = BackupController(
      service,
      SettingsRepository(db),
      db,
      tempDirectory: () async => Directory(dir.path),
      replaceDatabase: (copy) async {
        await db.close();
        await copy.copy(file.path);
        _open(); // the app reopens the database after a restore
      },
      onRestoring: restoringEvents.add,
    );
  }

  /// Closes and reopens the app (or the phone was switched off).
  Future<void> restartApp() async {
    await db.close();
    _open();
  }

  Future<SignInResult> connectGmail({String id = 'g-111'}) =>
      controller.connectAccount(
        id: id,
        email: 'besharat@gmail.com',
        remote: () async => service.drive,
      );

  Future<int> addHawala(String name, int amount, {TxType type = TxType.receive}) async {
    final id = await ledger.getOrCreatePerson(Section.hawala, name);
    final e = await ledger.addEntry(
      personId: id,
      section: Section.hawala,
      type: type,
      currency: Currency.afn,
      amount: amount,
    );
    return e.id;
  }

  Future<Map<Currency, int>> balanceOf(String name) async {
    final list = await ledger.personSummaries(Section.hawala);
    return list.firstWhere((s) => s.person.name == name).balances;
  }
}

void main() {
  late Directory root;
  late FakeDrive drive;

  setUp(() {
    root = Directory.systemTemp.createTempSync('auto_backup');
    drive = FakeDrive(Directory('${root.path}/drive')..createSync());
  });
  tearDown(() {
    try {
      root.deleteSync(recursive: true);
    } catch (_) {}
  });

  Phone newPhone(String name) =>
      Phone(Directory('${root.path}/$name')..createSync(), FakeService(drive));

  test('first connection backs up everything at once', () async {
    final phone = newPhone('a');
    await phone.addHawala('Ahmad', 5000);
    await CardRepository(phone.db).addEntry(
      cardNo: '6037',
      holderName: 'Karim',
      amount: 900,
    );

    final result = await phone.connectGmail();

    expect(result.outcome, SignInOutcome.backedUp);
    expect(drive.copies.single.generation, 1);
    expect(drive.copies.single.rows, 3); // person + entry + card entry
    expect(await phone.db.pendingSyncCount(), 0);
    expect(await phone.controller.lastBackupAt(), isNotNull);
    await phone.db.close();
  });

  test('new entry, edit and void are synced; nothing is uploaded twice',
      () async {
    final phone = newPhone('a');
    await phone.connectGmail();
    expect(drive.uploads, 1);

    // New entry.
    final entryId = await phone.addHawala('Ahmad', 5000);
    expect(await phone.db.pendingSyncCount(), greaterThan(0));
    expect(await phone.controller.syncPending(), SyncOutcome.uploaded);
    expect(await phone.db.pendingSyncCount(), 0);
    expect(drive.uploads, 2);

    // Nothing new: no duplicate backup.
    expect(await phone.controller.syncPending(), SyncOutcome.nothingToDo);
    expect(drive.uploads, 2);

    // Edit (phone number) + void, then one sync for both.
    final person = (await phone.ledger.personSummaries(Section.hawala)).single;
    await phone.ledger.updatePhone(person.person.id, '0700123456');
    await phone.ledger.voidEntry(entryId, reason: 'mistake');
    expect(await phone.controller.syncPending(), SyncOutcome.uploaded);
    expect(drive.uploads, 3);
    expect(drive.copies.first.generation, 3);
    await phone.db.close();
  });

  test('no internet: changes stay queued and go out when it returns',
      () async {
    final phone = newPhone('a');
    await phone.connectGmail();

    drive.online = false;
    await phone.addHawala('Ahmad', 700);
    expect(await phone.controller.syncPending(), SyncOutcome.failed);
    expect(await phone.db.pendingSyncCount(), greaterThan(0));
    expect(await phone.controller.lastError(), contains('no internet'));
    expect(drive.uploads, 1);

    drive.online = true;
    expect(await phone.controller.syncPending(), SyncOutcome.uploaded);
    expect(await phone.db.pendingSyncCount(), 0);
    expect(await phone.controller.lastError(), isNull);
    await phone.db.close();
  });

  test('app closed / phone off: the queue survives and is sent later',
      () async {
    final phone = newPhone('a');
    await phone.connectGmail();
    drive.online = false;
    await phone.addHawala('Ahmad', 300);
    await phone.addHawala('Ahmad', 200);

    await phone.restartApp(); // killed before any upload
    expect(await phone.db.pendingSyncCount(), greaterThan(0));

    drive.online = true;
    expect(await phone.controller.syncPending(), SyncOutcome.uploaded);
    expect(await phone.db.pendingSyncCount(), 0);
    await phone.db.close();
  });

  test('reinstall: same Gmail restores everything automatically', () async {
    final oldPhone = newPhone('old');
    await oldPhone.connectGmail();
    await oldPhone.addHawala('Ahmad', 5000);
    await oldPhone.addHawala('Ahmad', 1200, type: TxType.give);
    await oldPhone.ledger.voidEntry(
      (await oldPhone.ledger.addEntry(
        personId: (await oldPhone.ledger.personSummaries(Section.hawala))
            .single
            .person
            .id,
        section: Section.hawala,
        type: TxType.receive,
        currency: Currency.usd,
        amount: 10000,
      ))
          .id,
    );
    await SettingsRepository(oldPhone.db)
        .setValue('profile_hawala_name', 'Sarafi Besharat');
    await oldPhone.controller.syncPending();
    final before = await oldPhone.balanceOf('Ahmad');
    await oldPhone.db.close();

    // App deleted and installed again: empty database.
    final fresh = newPhone('fresh');
    expect(await fresh.db.dataRowCount(), 0);

    final result = await fresh.connectGmail();

    expect(result.outcome, SignInOutcome.restored);
    expect(fresh.restoringEvents, [true, false]); // UI blocked during restore
    expect(await fresh.balanceOf('Ahmad'), before);
    expect(before[Currency.afn], 3800);
    // The voided USD entry is back, still voided (and not counted).
    expect(before.containsKey(Currency.usd), isFalse);
    final restoredEntries = await fresh.db.select(fresh.db.ledgerEntries).get();
    expect(restoredEntries.length, 3);
    expect(
      restoredEntries.singleWhere((e) => e.currency == Currency.usd).voided,
      isTrue,
    );
    expect(
      await SettingsRepository(fresh.db).getValue('profile_hawala_name'),
      'Sarafi Besharat',
    );
    expect(await fresh.db.pendingSyncCount(), 0); // nothing re-uploaded
    expect(await fresh.controller.ownerEmail(), 'besharat@gmail.com');

    // And it keeps backing up afterwards.
    await fresh.addHawala('Ahmad', 100);
    expect(await fresh.controller.syncPending(), SyncOutcome.uploaded);
    await fresh.db.close();
  });

  test('an empty phone never overwrites the backup', () async {
    final oldPhone = newPhone('old');
    await oldPhone.addHawala('Ahmad', 5000);
    await oldPhone.connectGmail();
    await oldPhone.db.close();
    final uploadsBefore = drive.uploads;

    // Fresh install that still thinks it is connected, before restoring.
    final fresh = newPhone('fresh');
    await SettingsRepository(fresh.db)
        .setValue('backup_email', 'besharat@gmail.com');
    await SettingsRepository(fresh.db).setValue('backup_owner_id', 'g-111');

    expect(await fresh.controller.syncPending(), SyncOutcome.needsRestore);
    expect(drive.uploads, uploadsBefore);
    await fresh.db.close();
  });

  test('restore picks the newest copy that passes every check', () async {
    final phone = newPhone('a');
    await phone.addHawala('Ahmad', 1000);
    await phone.connectGmail(); // gen 1: 1000
    await phone.addHawala('Ahmad', 500);
    await phone.controller.syncPending(); // gen 2: 1500
    await phone.addHawala('Ahmad', 250);
    await phone.controller.syncPending(); // gen 3: 1750
    await phone.db.close();

    drive.corrupt(drive.copies.first.id); // gen 3 is damaged

    final fresh = newPhone('fresh');
    final result = await fresh.connectGmail();
    expect(result.outcome, SignInOutcome.restored);
    expect((await fresh.balanceOf('Ahmad'))[Currency.afn], 1500); // gen 2
    await fresh.db.close();
  });

  test('phone and Drive both have data: the user decides', () async {
    final oldPhone = newPhone('old');
    await oldPhone.addHawala('Ahmad', 5000);
    await oldPhone.connectGmail();
    await oldPhone.db.close();

    // New phone where entries were made before connecting the Gmail.
    final other = newPhone('other');
    await other.addHawala('Karim', 10);
    final result = await other.connectGmail();
    expect(result.outcome, SignInOutcome.needsDecision);
    expect(drive.copies.length, 1); // nothing overwritten yet
    await other.db.close();
  });

  test('automatic: saving an entry is backed up without any button; '
      'offline waits, back online sends', () async {
    final phone = newPhone('a');
    await phone.connectGmail();
    final network = StreamController<List<ConnectivityResult>>();
    var status = const SyncStatus();
    final sync = AutoSync(
      controller: phone.controller,
      db: phone.db,
      publish: (s) => status = s,
      current: () => status,
      connectivity: network.stream,
    )..start();
    await Future<void>.delayed(const Duration(seconds: 3));
    final start = drive.uploads;

    // A new entry is uploaded by itself shortly after saving.
    await phone.addHawala('Ahmad', 400);
    await Future<void>.delayed(syncDebounce + const Duration(seconds: 2));
    expect(drive.uploads, start + 1);
    expect(status.phase, SyncPhase.upToDate);

    // Internet lost: the change waits in the queue.
    drive.online = false;
    network.add([ConnectivityResult.none]);
    await phone.addHawala('Ahmad', 50);
    await Future<void>.delayed(syncDebounce + const Duration(seconds: 2));
    expect(drive.uploads, start + 1);
    expect(status.phase, SyncPhase.offline);
    expect(await phone.db.pendingSyncCount(), greaterThan(0));

    // Internet back: it is sent right away.
    drive.online = true;
    network.add([ConnectivityResult.wifi]);
    await Future<void>.delayed(const Duration(seconds: 3));
    expect(drive.uploads, start + 2);
    expect(await phone.db.pendingSyncCount(), 0);
    expect(status.phase, SyncPhase.upToDate);

    sync.dispose();
    await network.close();
    await phone.db.close();
  }, timeout: const Timeout(Duration(minutes: 1)));

  test('another Gmail cannot back up this phone', () async {
    final phone = newPhone('a');
    await phone.addHawala('Ahmad', 5000);
    await phone.connectGmail(id: 'g-111');
    await expectLater(
      phone.connectGmail(id: 'g-999'),
      throwsA(isA<OwnerMismatchException>()),
    );
    expect(drive.uploads, 1);
    await phone.db.close();
  });
}

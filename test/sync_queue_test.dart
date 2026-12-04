import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/data/card_repository.dart';
import 'package:personal_accounts/data/database/app_database.dart';
import 'package:personal_accounts/data/ledger_repository.dart';
import 'package:personal_accounts/data/models/enums.dart';
import 'package:personal_accounts/data/settings_repository.dart';

/// Every change to the data must be queued for backup by the database
/// itself, in the same transaction, so nothing is lost if the app dies.
void main() {
  late AppDatabase db;
  late LedgerRepository ledger;
  late SettingsRepository settings;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    ledger = LedgerRepository(db);
    settings = SettingsRepository(db);
  });
  tearDown(() => db.close());

  test('new entry, edit and void are all queued', () async {
    expect(await db.pendingSyncCount(), 0);
    final id = await ledger.getOrCreatePerson(Section.hawala, 'Ahmad');
    expect(await db.pendingSyncCount(), 1); // person insert
    final e = await ledger.addEntry(
      personId: id,
      section: Section.hawala,
      type: TxType.receive,
      currency: Currency.afn,
      amount: 1000,
    );
    expect(await db.pendingSyncCount(), 2); // entry insert
    await ledger.voidEntry(e.id, reason: 'typo');
    expect(await db.pendingSyncCount(), 3); // void = update
    await ledger.updatePhone(id, '0700');
    expect(await db.pendingSyncCount(), 4); // person update

    final rows = await db.select(db.syncQueue).get();
    expect(
      rows.map((r) => '${r.changedTable}:${r.operation}'),
      [
        'persons:insert',
        'ledger_entries:insert',
        'ledger_entries:update',
        'persons:update',
      ],
    );
  });

  test('card reader entries are queued', () async {
    await CardRepository(db).addEntry(
      cardNo: '6037',
      holderName: 'Karim',
      amount: 500,
    );
    expect(await db.pendingSyncCount(), 1);
  });

  test('user settings are queued, backup/sync bookkeeping is not', () async {
    await settings.setValue('profile_hawala_name', 'Sarafi');
    expect(await db.pendingSyncCount(), 1);
    await settings.setValue('backup_last_at', '2026-12-01');
    await settings.setValue('backup_owner_id', '111');
    await settings.setValue('sync_last_error', 'offline');
    await settings.deleteValue('sync_last_error');
    expect(await db.pendingSyncCount(), 1);
  });

  test('a backup clears only what it contains', () async {
    await ledger.getOrCreatePerson(Section.hawala, 'A');
    await ledger.getOrCreatePerson(Section.hawala, 'B');
    final upTo = await db.lastSyncQueueId(); // snapshot taken here
    await ledger.getOrCreatePerson(Section.hawala, 'C'); // during upload
    await db.clearSyncQueueUpTo(upTo);
    expect(await db.pendingSyncCount(), 1); // C still waits
  });

  test('dataRowCount tells an empty install from one with data', () async {
    expect(await db.dataRowCount(), 0);
    await settings.setValue('profile_hawala_name', 'x'); // settings only
    expect(await db.dataRowCount(), 0);
    await ledger.getOrCreatePerson(Section.khoraka, 'K');
    expect(await db.dataRowCount(), 1);
  });
}

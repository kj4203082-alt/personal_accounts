import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/data/database/app_database.dart';
import 'package:personal_accounts/data/journal_repository.dart';
import 'package:personal_accounts/data/ledger_repository.dart';
import 'package:personal_accounts/data/models/enums.dart';
import 'package:personal_accounts/data/sync/backup_files.dart';

/// A person can be deleted for good (details and all entries) only when
/// every entry is voided. Other people are never touched, and the delete
/// goes into the next automatic Drive backup.
void main() {
  late AppDatabase db;
  late LedgerRepository repo;
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = LedgerRepository(db);
  });
  tearDown(() async => db.close());

  Future<LedgerEntry> add(int personId, int amount) => repo.addEntry(
        personId: personId,
        section: Section.hawala,
        type: TxType.receive,
        currency: Currency.afn,
        amount: amount,
      );

  test('a person with an active entry is not deleted', () async {
    final id = await repo.getOrCreatePerson(Section.hawala, 'Ahmad');
    final a = await add(id, 5000);
    final b = await add(id, 700);
    await repo.voidEntry(b.id);

    expect(await repo.activeEntryCount(id), 1);
    expect(await repo.deletePersonIfAllVoided(id), isFalse);
    expect(await db.select(db.persons).get(), hasLength(1));
    expect(await db.select(db.ledgerEntries).get(), hasLength(2));
    expect(await repo.getEntry(a.id), isNotNull);
  });

  test('when all entries are voided the person is deleted completely',
      () async {
    final id = await repo.getOrCreatePerson(
      Section.hawala,
      'Ahmad',
      phone: '0700123456',
    );
    final a = await add(id, 5000);
    final b = await add(id, 700);
    await repo.voidEntry(a.id);
    await repo.voidEntry(b.id);

    // Someone else must stay untouched.
    final other = await repo.getOrCreatePerson(Section.hawala, 'Karim');
    await add(other, 300);

    final queuedBefore = await db.pendingSyncCount();
    expect(await repo.deletePersonIfAllVoided(id), isTrue);

    // Gone from the list (and so from PDFs, which use the same data).
    final people = await repo.personSummaries(Section.hawala);
    expect(people.map((s) => s.person.name), ['Karim']);
    expect(people.single.balances[Currency.afn], 300);

    // No details or entries left behind.
    final persons = await db.select(db.persons).get();
    expect(persons.map((p) => p.id), [other]);
    final entries = await db.select(db.ledgerEntries).get();
    expect(entries.every((e) => e.personId == other), isTrue);

    // Not in the daily journal either.
    final today = await JournalRepository(db).watchDay(DateTime.now()).first;
    expect(today, hasLength(1));

    // The delete goes into the next automatic backup.
    expect(await db.pendingSyncCount(), greaterThan(queuedBefore));
  });

  test('a voided person restored from a Drive backup can be deleted',
      () async {
    final id = await repo.getOrCreatePerson(Section.hawala, 'Ahmad');
    final e = await add(id, 100);
    await repo.voidEntry(e.id);

    // Same steps as a restore: export, prepare, open as the live database.
    final dir = await Directory.systemTemp.createTemp('restore_delete');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/backup.sqlite');
    await db.exportTo(file);
    prepareRestoredFile(file, ownerId: 'owner', ownerEmail: 'owner@test');

    final restored = AppDatabase(NativeDatabase(file));
    try {
      final r = LedgerRepository(restored);
      expect(await r.activeEntryCount(id), 0);
      expect(await r.deletePersonIfAllVoided(id), isTrue);
      expect(await restored.select(restored.persons).get(), isEmpty);
      expect(await restored.select(restored.ledgerEntries).get(), isEmpty);
    } finally {
      await restored.close();
    }
  });
}

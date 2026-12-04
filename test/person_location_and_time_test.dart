import 'dart:io';

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/core/theme/app_theme.dart';
import 'package:personal_accounts/data/card_repository.dart';
import 'package:personal_accounts/data/database/app_database.dart';
import 'package:personal_accounts/data/ledger_repository.dart';
import 'package:personal_accounts/data/models/enums.dart';
import 'package:personal_accounts/data/providers.dart';
import 'package:personal_accounts/data/sync/backup_files.dart';
import 'package:personal_accounts/features/ledger/person_page.dart';
import 'package:personal_accounts/features/ledger/section_config.dart';
import 'package:sqlite3/sqlite3.dart' as sql;

/// Customer location (schema 9) and transaction timestamps.
void main() {
  setUpAll(() async {
    final loader = FontLoader('Vazirmatn')
      ..addFont(rootBundle.load('assets/fonts/Vazirmatn-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Vazirmatn-Bold.ttf'));
    await loader.load();
  });

  late Directory tmp;
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('location_time');
  });
  tearDown(() async {
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  group('customer location', () {
    test('saved in place: replaced, trimmed, cleared; never duplicated',
        () async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = LedgerRepository(db);
      final id = await repo.getOrCreatePerson(Section.hawala, 'Ahmad');
      expect((await repo.getPerson(id)).location, isNull);

      await repo.updateLocation(id, '  کابل، کارته سه  ');
      expect((await repo.getPerson(id)).location, 'کابل، کارته سه');

      final queued = await db.pendingSyncCount();
      await repo.updateLocation(id, 'هرات، جاده ولایت');
      expect((await repo.getPerson(id)).location, 'هرات، جاده ولایت');
      // Still one customer: the location was updated, not added.
      expect(await db.select(db.persons).get(), hasLength(1));
      // The change goes into the automatic Drive backup.
      expect(await db.pendingSyncCount(), greaterThan(queued));

      await repo.updateLocation(id, '   ');
      expect((await repo.getPerson(id)).location, isNull);
      await db.close();
    });

    test('old database (schema 8) is upgraded without losing anything',
        () async {
      final file = File('${tmp.path}/accounts.sqlite');

      // Build a database with real data, then turn it back into the
      // exact shape of schema 8 (no persons.location column).
      var db = AppDatabase(NativeDatabase(file));
      var repo = LedgerRepository(db);
      final id = await repo.getOrCreatePerson(
        Section.hawala,
        'Ahmad',
        phone: '0700123456',
      );
      await repo.addEntry(
        personId: id,
        section: Section.hawala,
        type: TxType.receive,
        currency: Currency.afn,
        amount: 5000,
        commission: 100,
      );
      await repo.addEntry(
        personId: id,
        section: Section.hawala,
        type: TxType.give,
        currency: Currency.usd,
        amount: 2500,
      );
      final k = await repo.getOrCreatePerson(Section.khoraka, 'Karim');
      await repo.addEntry(
        personId: k,
        section: Section.khoraka,
        type: TxType.give,
        currency: Currency.afn,
        amount: 1250,
      );
      await CardRepository(db)
          .addEntry(cardNo: '6037', holderName: 'A', amount: 700);
      final before = await repo.personSummaries(Section.hawala);
      final entriesBefore = await db.select(db.ledgerEntries).get();
      await db.close();

      final raw = sql.sqlite3.open(file.path);
      raw.execute('ALTER TABLE persons DROP COLUMN location');
      raw.execute('PRAGMA user_version = 8');
      final cols = raw.select('PRAGMA table_info(persons)');
      expect(cols.map((c) => c['name']), isNot(contains('location')));
      raw.close();

      // Open with the new app: the migration adds the column.
      db = AppDatabase(NativeDatabase(file));
      repo = LedgerRepository(db);
      final after = await repo.personSummaries(Section.hawala);
      expect(after.single.person.name, 'Ahmad');
      expect(after.single.person.phone, '0700123456');
      expect(after.single.person.location, isNull);
      expect(after.single.balances, before.single.balances);
      final entriesAfter = await db.select(db.ledgerEntries).get();
      expect(entriesAfter.length, entriesBefore.length);
      for (var i = 0; i < entriesAfter.length; i++) {
        expect(entriesAfter[i].occurredAt, entriesBefore[i].occurredAt);
        expect(entriesAfter[i].amount, entriesBefore[i].amount);
        expect(entriesAfter[i].docNo, entriesBefore[i].docNo);
      }
      expect(
        (await repo.personSummaries(Section.khoraka)).single.balances,
        {Currency.afn: -1250},
      );
      expect(await CardRepository(db).currentTotal(), 700);

      // And the new field works on the upgraded database.
      await repo.updateLocation(id, 'کابل');
      expect((await repo.getPerson(id)).location, 'کابل');
      await db.close();
    });

    test('location is included in backup and restore', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = LedgerRepository(db);
      final id = await repo.getOrCreatePerson(Section.khoraka, 'Karim');
      await repo.updateLocation(id, 'مزار شریف');

      final file = File('${tmp.path}/backup.sqlite');
      await db.exportTo(file);
      await db.close();
      prepareRestoredFile(file, ownerId: 'o', ownerEmail: 'o@test');

      final restored = AppDatabase(NativeDatabase(file));
      expect(
        (await LedgerRepository(restored).getPerson(id)).location,
        'مزار شریف',
      );
      await restored.close();
    });
  });

  group('transaction date and time', () {
    test('saved automatically and kept when a ledger entry is edited',
        () async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = LedgerRepository(db);
      final id = await repo.getOrCreatePerson(Section.hawala, 'Ahmad');
      final start = DateTime.now();
      final e = await repo.addEntry(
        personId: id,
        section: Section.hawala,
        type: TxType.receive,
        currency: Currency.afn,
        amount: 5000,
      );
      expect(
        e.occurredAt.difference(start).inSeconds.abs(),
        lessThanOrEqualTo(2),
      );

      await Future<void>.delayed(const Duration(milliseconds: 1100));
      await repo.updateEntry(
        entryId: e.id,
        personId: id,
        section: Section.hawala,
        type: TxType.give,
        currency: Currency.afn,
        amount: 6000,
      );
      final edited = await repo.getEntry(e.id);
      expect(edited.amount, 6000);
      expect(edited.occurredAt, e.occurredAt);
      await db.close();
    });

    test('kept when a card-reader entry is edited', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = CardRepository(db);
      final e = await repo.addEntry(cardNo: '1', holderName: 'A', amount: 9);
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      await repo.updateEntry(
        entryId: e.id,
        cardNo: '2',
        holderName: 'B',
        amount: 10,
      );
      final edited = (await db.select(db.cardEntries).get()).single;
      expect(edited.holderName, 'B');
      expect(edited.occurredAt, e.occurredAt);
      await db.close();
    });
  });

  testWidgets('profile has no separate location row or edit option',
      (tester) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final db = AppDatabase(
      DatabaseConnection(NativeDatabase.memory(),
          closeStreamsSynchronously: true),
    );
    final repo = LedgerRepository(db);
    final id = await repo.getOrCreatePerson(Section.hawala, 'Ahmad');
    // A saved location stays in the database but is not a profile row.
    await repo.updateLocation(id, 'کابل، کارته سه');

    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
          home: PersonPage(config: hawalaConfig, personId: id),
        ),
      ),
    );
    await settle();
    expect(find.text('موقعیت / آدرس'), findsNothing);
    expect(find.byTooltip('موقعیت / آدرس'), findsNothing);
    expect(find.text('موقعیت ثبت نشده'), findsNothing);
    expect(find.text('کابل، کارته سه'), findsNothing);
    // The data itself is kept.
    expect((await repo.getPerson(id)).location, 'کابل، کارته سه');
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await db.close();
  });
}

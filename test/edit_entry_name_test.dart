import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/core/router/app_router.dart';
import 'package:personal_accounts/core/theme/app_theme.dart';
import 'package:personal_accounts/data/database/app_database.dart';
import 'package:personal_accounts/data/ledger_repository.dart';
import 'package:personal_accounts/data/models/enums.dart';
import 'package:personal_accounts/data/providers.dart';

/// Changing the person's name while editing an entry (hawala / khoraka):
/// either correct the customer's name everywhere, or move this one entry
/// to another customer. Two customers are never merged by accident.
void main() {
  setUpAll(() async {
    final loader = FontLoader('Vazirmatn')
      ..addFont(rootBundle.load('assets/fonts/Vazirmatn-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Vazirmatn-Bold.ttf'));
    await loader.load();
  });

  group('renamePerson', () {
    late AppDatabase db;
    late LedgerRepository repo;
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = LedgerRepository(db);
    });
    tearDown(() async => db.close());

    test('renames; entries and balance follow; spaces normalized', () async {
      final id = await repo.getOrCreatePerson(Section.hawala, 'Ahmd');
      await repo.addEntry(
        personId: id,
        section: Section.hawala,
        type: TxType.receive,
        currency: Currency.afn,
        amount: 5000,
      );
      final queued = await db.pendingSyncCount();
      await repo.renamePerson(id, '  Ahmad   Khan ');
      final s = (await repo.personSummaries(Section.hawala)).single;
      expect(s.person.id, id);
      expect(s.person.name, 'Ahmad Khan');
      expect(s.balances[Currency.afn], 5000);
      expect(await db.pendingSyncCount(), greaterThan(queued));
    });

    test('refuses an empty name or one another customer has', () async {
      final a = await repo.getOrCreatePerson(Section.hawala, 'A');
      await repo.getOrCreatePerson(Section.hawala, 'B');
      // Same name in another section is fine.
      await repo.getOrCreatePerson(Section.khoraka, 'C');
      expect(() => repo.renamePerson(a, '   '), throwsStateError);
      expect(() => repo.renamePerson(a, 'B'), throwsStateError);
      await repo.renamePerson(a, 'C');
      expect((await repo.getPerson(a)).name, 'C');
    });
  });

  Future<(AppDatabase, LedgerRepository)> pumpEdit(
    WidgetTester tester,
    Section section,
    Future<int> Function(LedgerRepository) makeEntry,
  ) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase(
      DatabaseConnection(NativeDatabase.memory(),
          closeStreamsSynchronously: true),
    );
    final repo = LedgerRepository(db);
    final entryId = await makeEntry(repo);
    final e = await repo.getEntry(entryId);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp.router(
          theme: AppTheme.light,
          builder: (context, child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
          routerConfig: appRouter,
        ),
      ),
    );
    final base = section == Section.hawala ? '/hawala' : '/khoraka';
    appRouter.go(
      '$base/entry?personId=${e.personId}&type=give&entryId=${e.id}',
    );
    await settle(tester);
    return (db, repo);
  }

  for (final section in Section.values) {
    testWidgets('${section.name}: correct the customer name everywhere',
        (tester) async {
      late int personId;
      late int other;
      final (db, repo) = await pumpEdit(tester, section, (repo) async {
        personId = await repo.getOrCreatePerson(section, 'کریم غلط');
        other = (await repo.addEntry(
          personId: personId,
          section: section,
          type: TxType.receive,
          currency: Currency.afn,
          amount: 300,
        ))
            .id;
        return (await repo.addEntry(
          personId: personId,
          section: section,
          type: TxType.give,
          currency: Currency.afn,
          amount: 1250,
        ))
            .id;
      });

      // Name is editable and no phone field appears in edit mode.
      final nameField = find.widgetWithText(TextFormField, 'کریم غلط');
      expect(nameField, findsOneWidget);
      expect(find.text('شماره تماس'), findsNothing);
      await tester.enterText(nameField, 'کریم درست');
      await settle(tester);
      await tester.tap(find.text('ذخیره'));
      await settle(tester);
      expect(find.text('نام شخص تغییر کرد'), findsOneWidget);
      await tester.tap(find.text('اصلاح نام مشتری'));
      await settle(tester);

      expect(tester.takeException(), isNull);
      final people = await repo.personSummaries(section);
      expect(people.single.person.id, personId);
      expect(people.single.person.name, 'کریم درست');
      // Both entries still belong to the same customer.
      expect((await repo.getEntry(other)).personId, personId);
      expect(people.single.balances[Currency.afn], 300 - 1250);

      await tester.pumpWidget(const SizedBox());
      await db.close();
    });
  }

  testWidgets('move only this entry to a new customer', (tester) async {
    late int ahmad;
    late int keep;
    late int moved;
    final (db, repo) = await pumpEdit(tester, Section.hawala, (repo) async {
      ahmad = await repo.getOrCreatePerson(Section.hawala, 'احمد');
      keep = (await repo.addEntry(
        personId: ahmad,
        section: Section.hawala,
        type: TxType.receive,
        currency: Currency.afn,
        amount: 5000,
      ))
          .id;
      moved = (await repo.addEntry(
        personId: ahmad,
        section: Section.hawala,
        type: TxType.give,
        currency: Currency.afn,
        amount: 700,
      ))
          .id;
      return moved;
    });

    await tester.enterText(
      find.widgetWithText(TextFormField, 'احمد'),
      'محمود',
    );
    await settle(tester);
    await tester.tap(find.text('ذخیره'));
    await settle(tester);
    await tester.tap(find.text('انتقال همین معامله'));
    await settle(tester);

    expect(tester.takeException(), isNull);
    final people = {
      for (final s in await repo.personSummaries(Section.hawala))
        s.person.name: s,
    };
    expect(people.keys, containsAll(['احمد', 'محمود']));
    expect((await repo.getEntry(keep)).personId, ahmad);
    expect((await repo.getEntry(moved)).personId, people['محمود']!.person.id);
    expect(people['احمد']!.balances[Currency.afn], 5000);
    expect(people['محمود']!.balances[Currency.afn], -700);

    await tester.pumpWidget(const SizedBox());
    await db.close();
  });

  testWidgets('existing name: only moving is offered (no accidental merge)',
      (tester) async {
    late int a;
    late int b;
    final (db, repo) = await pumpEdit(tester, Section.khoraka, (repo) async {
      a = await repo.getOrCreatePerson(Section.khoraka, 'الف');
      b = await repo.getOrCreatePerson(Section.khoraka, 'ب');
      return (await repo.addEntry(
        personId: a,
        section: Section.khoraka,
        type: TxType.give,
        currency: Currency.afn,
        amount: 100,
      ))
          .id;
    });

    await tester.enterText(find.widgetWithText(TextFormField, 'الف'), 'ب');
    await settle(tester);
    await tester.tap(find.text('ذخیره'));
    await settle(tester);
    expect(find.text('اصلاح نام مشتری'), findsNothing);
    await tester.tap(find.text('انتقال معامله'));
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect((await repo.getPerson(a)).name, 'الف');
    expect((await repo.getPerson(b)).name, 'ب');
    final entries = await db.select(db.ledgerEntries).get();
    expect(entries.single.personId, b);

    await tester.pumpWidget(const SizedBox());
    await db.close();
  });
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

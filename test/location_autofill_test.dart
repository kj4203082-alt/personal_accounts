import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/core/router/app_router.dart';
import 'package:personal_accounts/core/theme/app_theme.dart';
import 'package:personal_accounts/data/card_repository.dart';
import 'package:personal_accounts/data/database/app_database.dart';
import 'package:personal_accounts/data/ledger_repository.dart';
import 'package:personal_accounts/data/models/enums.dart';
import 'package:personal_accounts/data/profile_repository.dart';
import 'package:personal_accounts/data/providers.dart';
import 'package:personal_accounts/features/reports/person_report.dart';

/// The customer's location is kept once per customer and pre-filled in
/// new entries (hawala, khoraka, card reader); it always belongs to the
/// selected customer, and a new location updates it for future entries.
void main() {
  setUpAll(() async {
    final loader = FontLoader('Vazirmatn')
      ..addFont(rootBundle.load('assets/fonts/Vazirmatn-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Vazirmatn-Bold.ttf'));
    await loader.load();
  });

  group('ledger repository', () {
    late AppDatabase db;
    late LedgerRepository repo;
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = LedgerRepository(db);
    });
    tearDown(() async => db.close());

    Future<void> add(int id, Section s, String location) => repo.addEntry(
          personId: id,
          section: s,
          type: TxType.receive,
          currency: Currency.afn,
          amount: 100,
          location: location,
        );

    test('a new entry with a location updates the customer location',
        () async {
      final id = await repo.getOrCreatePerson(Section.hawala, 'A');
      expect(await repo.savedLocation(id), isNull);
      await add(id, Section.hawala, ' کابل ');
      expect((await repo.getPerson(id)).location, 'کابل');
      await add(id, Section.hawala, 'هرات');
      expect(await repo.savedLocation(id), 'هرات');
      // No location given: the saved one is kept, not cleared.
      await add(id, Section.hawala, '');
      expect(await repo.savedLocation(id), 'هرات');
      // Earlier entries keep their own location.
      final entries = await db.select(db.ledgerEntries).get();
      expect(entries.map((e) => e.location), ['کابل', 'هرات', '']);
    });

    test('each customer has their own location', () async {
      final a = await repo.getOrCreatePerson(Section.khoraka, 'A');
      final b = await repo.getOrCreatePerson(Section.khoraka, 'B');
      await add(a, Section.khoraka, 'کابل');
      await add(b, Section.khoraka, 'مزار');
      expect(await repo.savedLocation(a), 'کابل');
      expect(await repo.savedLocation(b), 'مزار');
    });

    test('older customers: falls back to the latest entry location, '
        'read-only', () async {
      final id = await repo.getOrCreatePerson(Section.hawala, 'Old');
      // Entries saved before customer locations existed: insert directly
      // so persons.location stays null.
      for (final (loc, at) in [
        ('قندهار', DateTime(2026, 1, 1)),
        ('غزنی', DateTime(2026, 2, 1)),
        ('', DateTime(2026, 3, 1)),
      ]) {
        await db.into(db.ledgerEntries).insert(
              LedgerEntriesCompanion.insert(
                personId: id,
                section: Section.hawala,
                type: TxType.give,
                currency: Currency.afn,
                amount: 10,
                docNo: 1000 + at.month,
                occurredAt: at,
                location: Value(loc),
              ),
            );
      }
      expect(await repo.savedLocation(id), 'غزنی');
      expect((await repo.getPerson(id)).location, isNull);
    });
  });

  test('card repository: latest location of that exact card only', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = CardRepository(db);
    await repo.addEntry(
      cardNo: '1111',
      holderName: 'A',
      amount: 5,
      location: 'کابل',
      at: DateTime(2026, 1, 1),
    );
    await repo.addEntry(
      cardNo: '1111',
      holderName: 'A',
      amount: 5,
      location: 'هرات',
      at: DateTime(2026, 2, 1),
    );
    await repo.addEntry(
      cardNo: '2222',
      holderName: 'A',
      amount: 5,
      location: 'مزار',
      at: DateTime(2026, 3, 1),
    );
    expect(await repo.lastLocationForCard('1111'), 'هرات');
    expect(await repo.lastLocationForCard(' 2222 '), 'مزار');
    expect(await repo.lastLocationForCard('3333'), isNull);
    expect(await repo.lastLocationForCard(''), isNull);
    await db.close();
  });

  test('customer PDF builds with the customer location', () async {
    final bytes = await buildPersonReport(
      personName: 'A',
      personLocation: 'کابل، کارته سه',
      section: Section.hawala,
      entries: const [],
      balances: const {},
      profile: const BusinessProfile(name: 'Test'),
    );
    expect(bytes, isNotEmpty);
  });

  Future<AppDatabase> pumpApp(WidgetTester tester, String route,
      Future<void> Function(AppDatabase db) seed) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase(
      DatabaseConnection(NativeDatabase.memory(),
          closeStreamsSynchronously: true),
    );
    await seed(db);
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
    appRouter.go(route);
    await settle(tester);
    return db;
  }

  String fieldText(WidgetTester tester, String label) => tester
      .widget<TextField>(
        find.descendant(
          of: find.widgetWithText(TextFormField, label),
          matching: find.byType(TextField),
        ),
      )
      .controller!
      .text;

  for (final section in Section.values) {
    final base = section == Section.hawala ? '/hawala' : '/khoraka';

    testWidgets('${section.name}: new entry from the profile is pre-filled',
        (tester) async {
      late int id;
      final db = await pumpApp(tester, '$base/entry?personId=1&type=give',
          (db) async {
        final repo = LedgerRepository(db);
        id = await repo.getOrCreatePerson(section, 'کریم');
        await repo.updateLocation(id, 'کابل، کارته سه');
      });
      expect(id, 1);
      expect(fieldText(tester, 'مکان'), 'کابل، کارته سه');
      expect(find.text('مکان ذخیره‌شدهٔ این مشتری'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'مبلغ'),
        '500',
      );
      await tester.tap(find.text('ذخیره'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      final entry = (await db.select(db.ledgerEntries).get()).single;
      expect(entry.personId, id);
      expect(entry.location, 'کابل، کارته سه');

      await tester.pumpWidget(const SizedBox());
      await db.close();
    });
  }

  testWidgets('typed name: own location, switches with the customer, '
      'never overwrites what the user typed', (tester) async {
    final db = await pumpApp(tester, '/hawala/entry', (db) async {
      final repo = LedgerRepository(db);
      final a = await repo.getOrCreatePerson(Section.hawala, 'احمد');
      await repo.updateLocation(a, 'کابل');
      final b = await repo.getOrCreatePerson(Section.hawala, 'محمود');
      await repo.updateLocation(b, 'هرات');
      await repo.getOrCreatePerson(Section.hawala, 'بدون مکان');
    });
    final name = find.widgetWithText(TextFormField, 'نام شخص');
    final location = find.widgetWithText(TextFormField, 'مکان');

    await tester.enterText(name, 'احمد');
    await settle(tester);
    expect(fieldText(tester, 'مکان'), 'کابل');

    await tester.enterText(name, 'محمود');
    await settle(tester);
    expect(fieldText(tester, 'مکان'), 'هرات');

    await tester.enterText(name, 'بدون مکان');
    await settle(tester);
    expect(fieldText(tester, 'مکان'), '');

    await tester.enterText(name, 'شخص جدید');
    await settle(tester);
    expect(fieldText(tester, 'مکان'), '');

    // A location typed by the user is kept when the name changes.
    await tester.enterText(location, 'جلال‌آباد');
    await tester.enterText(name, 'احمد');
    await settle(tester);
    expect(fieldText(tester, 'مکان'), 'جلال‌آباد');
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await db.close();
  });

  testWidgets('card reader: known card number fills its latest location',
      (tester) async {
    final db = await pumpApp(tester, '/cardreader/entry?groupId=1',
        (db) async {
      final repo = CardRepository(db);
      await repo.addEntry(
        cardNo: '6037991234567890',
        holderName: 'احمد',
        amount: 100,
        location: 'کابل',
        at: DateTime(2026, 1, 1),
      );
      await repo.addEntry(
        cardNo: '6037991234567890',
        holderName: 'احمد',
        amount: 100,
        location: 'کابل، شهر نو',
        at: DateTime(2026, 2, 1),
      );
      await repo.addEntry(
        cardNo: '5022290000000000',
        holderName: 'محمود',
        amount: 100,
        location: 'هرات',
      );
    });
    final card = find.widgetWithText(TextFormField, 'نمبر کارت');

    await tester.enterText(card, '6037991234567890');
    await settle(tester);
    expect(fieldText(tester, 'مکان و آدرس'), 'کابل، شهر نو');
    expect(find.text('آخرین مکان ثبت‌شده برای این کارت'), findsOneWidget);

    await tester.enterText(card, '5022290000000000');
    await settle(tester);
    expect(fieldText(tester, 'مکان و آدرس'), 'هرات');

    await tester.enterText(card, '1234');
    await settle(tester);
    expect(fieldText(tester, 'مکان و آدرس'), '');
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await db.close();
  });
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

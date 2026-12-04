import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/core/router/app_router.dart';
import 'package:personal_accounts/core/theme/app_theme.dart';
import 'package:personal_accounts/core/utils/date_format.dart';
import 'package:personal_accounts/data/card_repository.dart';
import 'package:personal_accounts/data/database/app_database.dart';
import 'package:personal_accounts/data/providers.dart';

/// Card reader (ثبت اول and ثبت دوم): the date and time of an entry can be
/// edited; untouched, the original timestamp is kept exactly.
void main() {
  setUpAll(() async {
    final loader = FontLoader('Vazirmatn')
      ..addFont(rootBundle.load('assets/fonts/Vazirmatn-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Vazirmatn-Bold.ttf'));
    await loader.load();
  });

  test('repository: date changes only when given; totals unchanged',
      () async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = CardRepository(db);
    final e = await repo.addEntry(cardNo: '1', holderName: 'A', amount: 900);
    await repo.updateEntry(
      entryId: e.id,
      cardNo: '1',
      holderName: 'A',
      amount: 900,
    );
    var row = (await db.select(db.cardEntries).get()).single;
    expect(row.occurredAt, e.occurredAt);

    final newAt = DateTime(2026, 11, 20, 9, 15);
    await repo.updateEntry(
      entryId: e.id,
      cardNo: '1',
      holderName: 'A',
      amount: 900,
      occurredAt: newAt,
    );
    row = (await db.select(db.cardEntries).get()).single;
    expect(row.occurredAt, newAt);
    expect(row.docNo, e.docNo);
    expect(await repo.currentTotal(), 900);
    await db.close();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<(AppDatabase, CardEntry)> openEdit(
    WidgetTester tester,
    int group,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase(
      DatabaseConnection(NativeDatabase.memory(),
          closeStreamsSynchronously: true),
    );
    final e = await CardRepository(db).addEntry(
      groupId: group,
      cardNo: '6037991234567890',
      holderName: 'احمد',
      amount: 25000,
    );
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
    appRouter.go('/cardreader/group/$group');
    await settle(tester);
    final edit = find.byTooltip('ویرایش ثبت');
    await tester.ensureVisible(edit);
    await settle(tester);
    await tester.tap(edit);
    await settle(tester);
    return (db, e);
  }

  for (final group in const [1, 2]) {
    testWidgets('group $group: edit date and time of an entry',
        (tester) async {
      final (db, e) = await openEdit(tester, group);
      expect(find.text('تاریخ و ساعت ثبت'), findsOneWidget);
      expect(find.textContaining(jalaliDate(e.occurredAt)), findsWidgets);

      await tester.tap(find.text('تاریخ و ساعت'));
      await settle(tester);
      final fields = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.at(0), '14050815');
      await tester.enterText(fields.at(1), '1745');
      await tester.tap(find.text('تأیید'));
      await settle(tester);
      await tester.tap(find.text('ذخیره'));
      await settle(tester);

      expect(tester.takeException(), isNull);
      final row = (await db.select(db.cardEntries).get()).single;
      expect(jalaliDateAscii(row.occurredAt), '1405/08/15');
      expect(timeAscii(row.occurredAt), '17:45');
      expect(row.groupId, group);
      expect(row.amount, 25000);
      expect(row.docNo, e.docNo);
      // The list shows the new date and time.
      expect(find.textContaining('۱۴۰۵/۰۸/۱۵'), findsOneWidget);
      expect(find.textContaining('۱۷:۴۵'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await db.close();
    });
  }

  testWidgets('saving without changing the date keeps it exactly',
      (tester) async {
    final (db, e) = await openEdit(tester, 1);
    await tester.tap(find.text('تاریخ و ساعت'));
    await settle(tester);
    await tester.tap(find.text('تأیید'));
    await settle(tester);
    await tester.tap(find.text('ذخیره'));
    await settle(tester);
    final row = (await db.select(db.cardEntries).get()).single;
    expect(row.occurredAt, e.occurredAt);
    await tester.pumpWidget(const SizedBox());
    await db.close();
  });

  testWidgets('new card entry: no date field (saved automatically)',
      (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase(
      DatabaseConnection(NativeDatabase.memory(),
          closeStreamsSynchronously: true),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: appRouter,
        ),
      ),
    );
    appRouter.go('/cardreader/entry?groupId=2');
    await settle(tester);
    expect(find.text('تاریخ و ساعت ثبت'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await db.close();
  });
}

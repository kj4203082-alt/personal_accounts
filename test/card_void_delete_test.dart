import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/core/router/app_router.dart';
import 'package:personal_accounts/core/theme/app_theme.dart';
import 'package:personal_accounts/data/card_repository.dart';
import 'package:personal_accounts/data/database/app_database.dart';
import 'package:personal_accounts/data/providers.dart';

/// Card reader, both groups (ثبت اول / ثبت دوم): an active entry can be
/// voided; a voided entry can be deleted for good. Only voided entries can
/// be deleted, and the other group is never touched.
void main() {
  setUpAll(() async {
    final loader = FontLoader('Vazirmatn')
      ..addFont(rootBundle.load('assets/fonts/Vazirmatn-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Vazirmatn-Bold.ttf'));
    await loader.load();
  });

  test('repository: only a voided card entry can be deleted', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = CardRepository(db);
    final a = await repo.addEntry(cardNo: '1111', holderName: 'A', amount: 500);
    final b = await repo.addEntry(cardNo: '2222', holderName: 'B', amount: 300);

    expect(await repo.deleteVoidedEntry(a.id), isFalse);
    expect(await repo.currentTotal(), 800);

    await repo.voidEntry(b.id);
    expect(await repo.currentTotal(), 500);
    final queued = await db.pendingSyncCount();
    expect(await repo.deleteVoidedEntry(b.id), isTrue);
    expect(await repo.currentTotal(), 500);
    final left = await db.select(db.cardEntries).get();
    expect(left.map((e) => e.id), [a.id]);
    // The delete goes into the next automatic backup.
    expect(await db.pendingSyncCount(), greaterThan(queued));
    await db.close();
  });

  for (final group in const [1, 2]) {
    testWidgets('group $group: void then delete from the list',
        (tester) async {
      tester.view.physicalSize = const Size(390, 860);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final db = AppDatabase(
        DatabaseConnection(NativeDatabase.memory(),
            closeStreamsSynchronously: true),
      );
      final repo = CardRepository(db);
      await repo.addEntry(
        groupId: group,
        cardNo: '6037991234567890',
        holderName: 'دارنده کارت',
        amount: 25000,
      );
      final other = await repo.addEntry(
        groupId: group == 1 ? 2 : 1,
        cardNo: '5022291234567890',
        holderName: 'بخش دیگر',
        amount: 9000,
      );

      Future<void> settle() async {
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp.router(
            theme: AppTheme.light,
            builder: (context, child) => Directionality(
              textDirection: TextDirection.rtl,
              child: child!,
            ),
            routerConfig: appRouter,
          ),
        ),
      );
      appRouter.go('/cardreader/group/$group');
      await settle();

      // Active: edit and void, no delete.
      expect(find.byTooltip('ویرایش ثبت'), findsOneWidget);
      expect(find.byTooltip('حذف ثبت'), findsNothing);
      final voidButton = find.byTooltip('باطل کردن ثبت');
      await tester.ensureVisible(voidButton);
      await settle();
      await tester.tap(voidButton);
      await settle();
      await tester.tap(find.text('باطل کن'));
      await settle();

      // Voided: only delete.
      expect(find.byTooltip('ویرایش ثبت'), findsNothing);
      expect(find.byTooltip('باطل کردن ثبت'), findsNothing);
      final deleteButton = find.byTooltip('حذف ثبت');
      expect(deleteButton, findsOneWidget);
      await tester.ensureVisible(deleteButton);
      await settle();
      await tester.tap(deleteButton);
      await settle();
      expect(find.text('حذف کامل این ثبت؟'), findsOneWidget);
      await tester.tap(find.text('حذف کن'));
      await settle();

      expect(tester.takeException(), isNull);
      expect(find.text('ثبت حذف شد.'), findsOneWidget);
      expect(find.text('دارنده کارت'), findsNothing);
      final left = await db.select(db.cardEntries).get();
      expect(left.map((e) => e.id), [other.id]);
      expect(left.single.voided, isFalse);

      await tester.pumpWidget(const SizedBox());
      await db.close();
    });
  }
}

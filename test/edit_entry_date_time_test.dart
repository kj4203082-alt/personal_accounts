import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/core/router/app_router.dart';
import 'package:personal_accounts/core/theme/app_theme.dart';
import 'package:personal_accounts/core/utils/date_format.dart';
import 'package:personal_accounts/core/utils/date_time_dialog.dart';
import 'package:personal_accounts/data/database/app_database.dart';
import 'package:personal_accounts/data/ledger_repository.dart';
import 'package:personal_accounts/data/models/enums.dart';
import 'package:personal_accounts/data/providers.dart';

/// Editing the date and time of a hawala / khoraka entry.
void main() {
  setUpAll(() async {
    final loader = FontLoader('Vazirmatn')
      ..addFont(rootBundle.load('assets/fonts/Vazirmatn-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Vazirmatn-Bold.ttf'));
    await loader.load();
  });

  group('parseJalaliDateTime', () {
    test('valid Shamsi date and time, Persian or ASCII digits', () {
      final a = parseJalaliDateTime('1405/09/12', '14:30')!;
      expect(jalaliDateAscii(a), '1405/09/12');
      expect(timeAscii(a), '14:30');
      final b = parseJalaliDateTime('۱۴۰۵/۰۱/۰۱', '۰۸:۰۵')!;
      expect(jalaliDateAscii(b), '1405/01/01');
      expect(timeAscii(b), '08:05');
    });

    test('rejects impossible dates and times', () {
      expect(parseJalaliDateTime('1405/13/01', '10:00'), isNull);
      expect(parseJalaliDateTime('1405/07/31', '10:00'), isNull);
      expect(parseJalaliDateTime('1405/09/12', '24:00'), isNull);
      expect(parseJalaliDateTime('1405/09/12', '10:60'), isNull);
      expect(parseJalaliDateTime('1405/09', '10:00'), isNull);
      expect(parseJalaliDateTime('', ''), isNull);
    });
  });

  test('repository: date changes only when given; balance unchanged',
      () async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = LedgerRepository(db);
    final id = await repo.getOrCreatePerson(Section.hawala, 'Ahmad');
    final e = await repo.addEntry(
      personId: id,
      section: Section.hawala,
      type: TxType.receive,
      currency: Currency.afn,
      amount: 5000,
    );
    final before = (await repo.personSummaries(Section.hawala)).single;

    // Not given: original kept.
    await repo.updateEntry(
      entryId: e.id,
      personId: id,
      section: Section.hawala,
      type: TxType.receive,
      currency: Currency.afn,
      amount: 5000,
    );
    expect((await repo.getEntry(e.id)).occurredAt, e.occurredAt);

    // Given: saved, nothing else changes.
    final newAt = DateTime(2026, 11, 20, 9, 15);
    await repo.updateEntry(
      entryId: e.id,
      personId: id,
      section: Section.hawala,
      type: TxType.receive,
      currency: Currency.afn,
      amount: 5000,
      occurredAt: newAt,
    );
    final edited = await repo.getEntry(e.id);
    expect(edited.occurredAt, newAt);
    expect(edited.docNo, e.docNo);
    final after = (await repo.personSummaries(Section.hawala)).single;
    expect(after.balances, before.balances);
    await db.close();
  });

  for (final section in Section.values) {
    testWidgets('${section.name}: edit date and time from the entry form',
        (tester) async {
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final db = AppDatabase(
        DatabaseConnection(NativeDatabase.memory(),
            closeStreamsSynchronously: true),
      );
      final repo = LedgerRepository(db);
      final id = await repo.getOrCreatePerson(section, 'کریم');
      final e = await repo.addEntry(
        personId: id,
        section: section,
        type: TxType.give,
        currency: Currency.afn,
        amount: 1250,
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
      final base = section == Section.hawala ? '/hawala' : '/khoraka';
      appRouter.go('$base/entry?personId=$id&type=give&entryId=${e.id}');
      await settle();

      // The current date and time are shown.
      expect(
        find.textContaining(jalaliDate(e.occurredAt)),
        findsOneWidget,
      );
      await tester.tap(find.text('تاریخ و ساعت'));
      await settle();
      final fields = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.at(0), '14050815');
      await tester.enterText(fields.at(1), '0930');
      await tester.tap(find.text('تأیید'));
      await settle();
      expect(find.textContaining('۱۴۰۵/۰۸/۱۵'), findsOneWidget);

      await tester.tap(find.text('ذخیره'));
      await settle();

      expect(tester.takeException(), isNull);
      final edited = await repo.getEntry(e.id);
      expect(jalaliDateAscii(edited.occurredAt), '1405/08/15');
      expect(timeAscii(edited.occurredAt), '09:30');
      expect(edited.amount, 1250);
      expect(edited.docNo, e.docNo);

      await tester.pumpWidget(const SizedBox());
      await db.close();
    });
  }

  testWidgets('saving without touching the date keeps it exactly',
      (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase(
      DatabaseConnection(NativeDatabase.memory(),
          closeStreamsSynchronously: true),
    );
    final repo = LedgerRepository(db);
    final id = await repo.getOrCreatePerson(Section.hawala, 'Ahmad');
    final e = await repo.addEntry(
      personId: id,
      section: Section.hawala,
      type: TxType.receive,
      currency: Currency.afn,
      amount: 5000,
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
    appRouter.go('/hawala/entry?personId=$id&type=receive&entryId=${e.id}');
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // Open the dialog and confirm without changes, then save.
    await tester.tap(find.text('تاریخ و ساعت'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('تأیید'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('ذخیره'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect((await repo.getEntry(e.id)).occurredAt, e.occurredAt);
    await tester.pumpWidget(const SizedBox());
    await db.close();
  });
}

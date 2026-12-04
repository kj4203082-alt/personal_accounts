import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/core/theme/app_theme.dart';
import 'package:personal_accounts/core/utils/money_format.dart';
import 'package:personal_accounts/data/database/app_database.dart';
import 'package:personal_accounts/data/ledger_repository.dart';
import 'package:personal_accounts/data/models/enums.dart';
import 'package:personal_accounts/data/providers.dart';
import 'package:personal_accounts/features/ledger/person_page.dart';
import 'package:personal_accounts/features/ledger/section_config.dart';

/// The customer profile must render without overflow on common phone
/// widths, with the totals read from the database: credit (طلب) and debt
/// (بدهی) per currency, never summed across currencies.
void main() {
  setUpAll(() async {
    final loader = FontLoader('Vazirmatn')
      ..addFont(rootBundle.load('assets/fonts/Vazirmatn-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Vazirmatn-Bold.ttf'));
    await loader.load();
  });

  for (final width in const [360.0, 390.0, 430.0]) {
    testWidgets('${width.toInt()}dp: profile renders with DB totals',
        (tester) async {
      tester.view.physicalSize = Size(width, 860);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final db = AppDatabase(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      );
      final ledger = LedgerRepository(db);
      final id = await ledger.getOrCreatePerson(
        Section.hawala,
        'محمد ایوب بشارت فرزند عبدالرحیم خان از ولایت هرات',
        phone: '0700123456',
      );
      // Very large credit in IRT and a debt in AFN.
      await ledger.addEntry(
        personId: id,
        section: Section.hawala,
        type: TxType.receive,
        currency: Currency.irt,
        amount: 98765432100,
      );
      await ledger.addEntry(
        personId: id,
        section: Section.hawala,
        type: TxType.give,
        currency: Currency.afn,
        amount: 174930,
      );
      // An empty customer still renders (dash in both totals).
      final empty = await ledger.getOrCreatePerson(Section.hawala, 'کریم');

      for (final personId in [id, empty]) {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [databaseProvider.overrideWithValue(db)],
            child: MaterialApp(
              theme: AppTheme.light,
              locale: const Locale('fa'),
              builder: (context, child) => Directionality(
                textDirection: TextDirection.rtl,
                child: child!,
              ),
              home: PersonPage(config: hawalaConfig, personId: personId),
            ),
          ),
        );
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(tester.takeException(), isNull);
        expect(find.text('پروفایل مشتری'), findsOneWidget);
        expect(find.text('مجموع طلب'), findsOneWidget);
        expect(find.text('مجموع بدهی'), findsOneWidget);
        expect(find.byTooltip('گزارش PDF'), findsOneWidget);
      }

      // The totals shown for the first customer come from the ledger:
      // receive (رسید) is the customer's credit, give (برد) is the debt.
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: AppTheme.light,
            builder: (context, child) => Directionality(
              textDirection: TextDirection.rtl,
              child: child!,
            ),
            home: PersonPage(config: hawalaConfig, personId: id),
          ),
        ),
      );
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull);
      // Shown in the header total and again in the history row.
      expect(find.text(formatMoney(98765432100, Currency.irt)), findsWidgets);
      expect(
        find.descendant(
          of: find.byType(FittedBox),
          matching: find.text(formatMoney(98765432100, Currency.irt)),
        ),
        findsOneWidget,
      );
      expect(find.text(formatMoney(174930, Currency.afn)), findsWidgets);

      await tester.pumpWidget(const SizedBox());
      await db.close();
    });
  }
}

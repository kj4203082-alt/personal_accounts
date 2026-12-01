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
import 'package:personal_accounts/data/ledger_repository.dart';
import 'package:personal_accounts/data/models/enums.dart';
import 'package:personal_accounts/data/providers.dart';

/// Opens every page with sample data on a small phone screen and fails on
/// any layout overflow or exception, so the redesign stays usable on
/// small devices.
void main() {
  setUpAll(() async {
    // Real Dari font, so text widths match the phone.
    final loader = FontLoader('Vazirmatn')
      ..addFont(rootBundle.load('assets/fonts/Vazirmatn-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Vazirmatn-Bold.ttf'));
    await loader.load();
  });

  const routes = [
    '/',
    '/hawala',
    '/khoraka',
    '/cardreader',
    '/cardreader/group/1',
    '/journal',
    '/reports',
    '/settings',
    '/hawala/person/1',
    '/khoraka/person/2',
    '/hawala/entry',
    '/khoraka/entry',
    '/cardreader/entry?groupId=1',
  ];

  for (final size in const [Size(360, 740), Size(412, 915)]) {
    for (final route in routes) {
      testWidgets('${size.width.toInt()}dp: $route renders cleanly',
          (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final db = AppDatabase(
          DatabaseConnection(
            NativeDatabase.memory(),
            closeStreamsSynchronously: true,
          ),
        );
        final ledger = LedgerRepository(db);
        final ahmad = await ledger.getOrCreatePerson(
          Section.hawala,
          'محمد ایوب بشارت',
          phone: '0700123456',
        );
        await ledger.addEntry(
          personId: ahmad,
          section: Section.hawala,
          type: TxType.receive,
          currency: Currency.irt,
          amount: 5000000,
          commission: 1000,
          description: 'توسط بانک صادرات',
        );
        await ledger.addEntry(
          personId: ahmad,
          section: Section.hawala,
          type: TxType.give,
          currency: Currency.afn,
          amount: 174930,
        );
        final karim = await ledger.getOrCreatePerson(
          Section.khoraka,
          'کریم',
        );
        await ledger.addEntry(
          personId: karim,
          section: Section.khoraka,
          type: TxType.give,
          currency: Currency.afn,
          amount: 1250,
          description: '۵ کیلو برنج، ۱ روغن',
        );
        await CardRepository(db).addEntry(
          cardNo: '6037991234567890',
          holderName: 'احمد',
          amount: 25000,
          location: 'کابل',
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [databaseProvider.overrideWithValue(db)],
            child: MaterialApp.router(
              theme: AppTheme.light,
              locale: const Locale('fa'),
              builder: (context, child) => Directionality(
                textDirection: TextDirection.rtl,
                child: child!,
              ),
              routerConfig: appRouter,
            ),
          ),
        );
        appRouter.go(route);
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }

        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await db.close();
      });
    }
  }
}

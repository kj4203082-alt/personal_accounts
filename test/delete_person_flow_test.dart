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

/// Voided entry -> menu -> «حذف مشتری» -> confirm: the app goes back to
/// the list and the person is gone from the database.
void main() {
  setUpAll(() async {
    final loader = FontLoader('Vazirmatn')
      ..addFont(rootBundle.load('assets/fonts/Vazirmatn-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Vazirmatn-Bold.ttf'));
    await loader.load();
  });

  testWidgets('deleting a fully voided person from the profile',
      (tester) async {
    tester.view.physicalSize = const Size(390, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final db = AppDatabase(
      DatabaseConnection(NativeDatabase.memory(),
          closeStreamsSynchronously: true),
    );
    final ledger = LedgerRepository(db);
    final id = await ledger.getOrCreatePerson(Section.hawala, 'مشتری حذفی');
    final e = await ledger.addEntry(
      personId: id,
      section: Section.hawala,
      type: TxType.receive,
      currency: Currency.afn,
      amount: 5000,
    );
    await ledger.voidEntry(e.id);
    final keep = await ledger.getOrCreatePerson(Section.hawala, 'کریم');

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
          builder: (context, child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
          routerConfig: appRouter,
        ),
      ),
    );
    appRouter.go('/hawala/person/$id');
    await settle();

    await tester.ensureVisible(find.byTooltip('عملیات'));
    await settle();
    await tester.tap(find.byTooltip('عملیات'));
    await settle();
    // The item in the ⋮ menu (the profile also has a button with this text).
    await tester.tap(
      find.descendant(
        of: find.byType(PopupMenuItem<String>),
        matching: find.text('حذف مشتری'),
      ),
    );
    await settle();
    expect(find.text('حذف کامل این مشتری؟'), findsOneWidget);
    await tester.tap(find.text('حذف کن'));
    await settle();

    expect(tester.takeException(), isNull);
    expect(
      appRouter.routerDelegate.currentConfiguration.uri.path,
      '/hawala',
    );
    final persons = await db.select(db.persons).get();
    expect(persons.map((p) => p.id), [keep]);
    expect(await db.select(db.ledgerEntries).get(), isEmpty);
    expect(find.text('مشتری حذفی'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await db.close();
  });

  testWidgets('profile button deletes a person with no entries; '
      'hidden while an entry is active', (tester) async {
    tester.view.physicalSize = const Size(390, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final db = AppDatabase(
      DatabaseConnection(NativeDatabase.memory(),
          closeStreamsSynchronously: true),
    );
    final ledger = LedgerRepository(db);
    final empty = await ledger.getOrCreatePerson(Section.hawala, 'بدون ثبت');
    final active = await ledger.getOrCreatePerson(Section.hawala, 'فعال');
    await ledger.addEntry(
      personId: active,
      section: Section.hawala,
      type: TxType.receive,
      currency: Currency.afn,
      amount: 900,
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
          builder: (context, child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
          routerConfig: appRouter,
        ),
      ),
    );

    // Active entry: no delete button.
    appRouter.go('/hawala/person/$active');
    await settle();
    expect(find.widgetWithText(OutlinedButton, 'حذف مشتری'), findsNothing);

    // No entries at all: the button is there and deletes the person.
    appRouter.go('/hawala/person/$empty');
    await settle();
    final button = find.widgetWithText(OutlinedButton, 'حذف مشتری');
    await tester.ensureVisible(button);
    await settle();
    await tester.tap(button);
    await settle();
    await tester.tap(find.text('حذف کن'));
    await settle();

    expect(tester.takeException(), isNull);
    expect(appRouter.routerDelegate.currentConfiguration.uri.path, '/hawala');
    expect(find.text('مشتری حذف شد.'), findsOneWidget);
    final persons = await db.select(db.persons).get();
    expect(persons.map((p) => p.id), [active]);
    expect(await db.select(db.ledgerEntries).get(), hasLength(1));

    await tester.pumpWidget(const SizedBox());
    await db.close();
  });
}

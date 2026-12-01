import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/core/card_strings.dart';
import 'package:personal_accounts/core/router/app_router.dart';
import 'package:personal_accounts/data/database/app_database.dart';
import 'package:personal_accounts/data/providers.dart';

/// Full UI flow through the real router: card-reader home -> group list ->
/// new entry form -> save -> back to the list. The saved entry must show
/// without restarting the app.
void main() {
  Future<void> frames(WidgetTester tester, [int n = 10]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  for (final (label, groupId) in [('ثبت جدید اول', 1), ('ثبت جدید دوم', 2)]) {
    testWidgets('$label: saved entry appears immediately', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      // Test fonts are much wider than Vazirmatn; a wide screen avoids
      // overflows that would not happen on a real phone.
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final db = AppDatabase(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp.router(routerConfig: appRouter),
        ),
      );
      appRouter.go('/cardreader');
      await frames(tester);

      await tester.tap(find.text(label));
      await frames(tester);
      expect(find.text(CardStrings.noEntries), findsOneWidget);

      await tester.tap(find.text(CardStrings.newEntry).last);
      await frames(tester);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), '6037991');
      await tester.enterText(fields.at(1), 'Karim $groupId');
      await tester.enterText(fields.at(3), '5000');
      await tester.tap(find.text(CardStrings.save));
      await frames(tester, 20);

      // Back on the list: no restart needed.
      expect(find.byType(TextFormField), findsNothing);
      expect(find.text(CardStrings.noEntries), findsNothing);
      expect(find.text('Karim $groupId'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await db.close();
    });
  }
}

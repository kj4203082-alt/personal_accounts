import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/data/database/app_database.dart';
import 'package:personal_accounts/data/providers.dart';

/// Regression test: an entry saved while the list page is covered by the
/// form page (Riverpod pauses the list's subscription then) must appear as
/// soon as the user comes back, without restarting the app.
void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> wait() => Future<void>.delayed(const Duration(milliseconds: 150));

  for (final groupId in [1, 2]) {
    test('group $groupId: entry saved while list is hidden shows on return',
        () async {
      final sub = container.listen(cardEntriesProvider(groupId), (_, _) {});
      await wait();
      expect(container.read(cardEntriesProvider(groupId)).value, isEmpty);

      sub.pause(); // list page covered by the form page
      await container.read(cardRepositoryProvider).addEntry(
            groupId: groupId,
            cardNo: '6037',
            holderName: 'Karim $groupId',
            amount: 5000,
          );
      await wait();
      sub.resume(); // back on the list page
      await wait();

      final list = container.read(cardEntriesProvider(groupId)).value!;
      expect([for (final r in list) r.entry.holderName], ['Karim $groupId']);
      sub.close();
    });

    test('group $groupId: entry saved while list is visible shows at once',
        () async {
      final sub = container.listen(cardEntriesProvider(groupId), (_, _) {});
      await wait();
      await container.read(cardRepositoryProvider).addEntry(
            groupId: groupId,
            cardNo: '6037',
            holderName: 'Visible $groupId',
            amount: 100,
          );
      await wait();
      final list = container.read(cardEntriesProvider(groupId)).value!;
      expect(list.single.entry.holderName, 'Visible $groupId');
      sub.close();
    });
  }

  test('total on the card-reader home updates after saving', () async {
    final sub = container.listen(cardTotalProvider, (_, _) {});
    await wait();
    sub.pause();
    await container.read(cardRepositoryProvider).addEntry(
          groupId: 2,
          cardNo: '1',
          holderName: 'A',
          amount: 700,
        );
    await wait();
    sub.resume();
    await wait();
    expect(container.read(cardTotalProvider).value, 700);
    sub.close();
  });
}

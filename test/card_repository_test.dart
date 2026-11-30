import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/data/card_repository.dart';
import 'package:personal_accounts/data/database/app_database.dart';

void main() {
  late AppDatabase db;
  late CardRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = CardRepository(db);
  });

  tearDown(() async => db.close());

  test('empty at first', () async {
    expect(await repo.currentTotal(), 0);
    expect(await repo.allWithRunningTotal(), isEmpty);
  });

  test('document numbers start at 1001', () async {
    final e1 = await repo.addEntry(
      cardNo: '1111',
      holderName: 'Ahmad Khan',
      amount: 1000,
    );
    final e2 = await repo.addEntry(
      cardNo: '2222',
      holderName: 'Karim',
      amount: 500,
    );
    expect(e1.docNo, 1001);
    expect(e2.docNo, 1002);
  });

  test('running total adds up in order', () async {
    await repo.addEntry(cardNo: '1', holderName: 'A', amount: 1000);
    await repo.addEntry(cardNo: '2', holderName: 'B', amount: 500);
    await repo.addEntry(cardNo: '3', holderName: 'C', amount: 250);

    final rows = await repo.allWithRunningTotal();
    expect(rows.map((r) => r.runningTotal).toList(), [1000, 1500, 1750]);
    expect(await repo.currentTotal(), 1750);
  });

  test('empty holder name is rejected', () {
    expect(
      repo.addEntry(cardNo: '1', holderName: '  ', amount: 100),
      throwsArgumentError,
    );
  });

  test('zero or negative amount is rejected', () {
    expect(
      repo.addEntry(cardNo: '1', holderName: 'A', amount: 0),
      throwsArgumentError,
    );
    expect(
      repo.addEntry(cardNo: '1', holderName: 'A', amount: -5),
      throwsArgumentError,
    );
  });

  test('voided entry does not count toward the total but stays in the list', () async {
    final e = await repo.addEntry(cardNo: '1', holderName: 'A', amount: 1000);
    await repo.addEntry(cardNo: '2', holderName: 'B', amount: 500);
    await repo.voidEntry(e.id, reason: 'mistake');

    final rows = await repo.allWithRunningTotal();
    expect(rows.length, 2);
    expect(rows.first.entry.voided, isTrue);
    expect(rows.first.runningTotal, 0);
    expect(rows.last.runningTotal, 500);
    expect(await repo.currentTotal(), 500);
  });
}
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/data/models/enums.dart';
import 'package:personal_accounts/data/models/totals.dart';
void main() {
  test('no people gives empty totals', () {
    final t = computeTotals([]);
    expect(t.owedToYou, isEmpty);
    expect(t.youOwe, isEmpty);
  });
  test('a person who owes you adds to owedToYou', () {
    final t = computeTotals([
      {Currency.usd: -106000},
    ]);
    expect(t.owedToYou[Currency.usd], 106000);
    expect(t.youOwe, isEmpty);
  });
  test('a person with a credit adds to youOwe', () {
    final t = computeTotals([
      {Currency.afn: 500},
    ]);
    expect(t.youOwe[Currency.afn], 500);
    expect(t.owedToYou, isEmpty);
  });
  test('same currency is summed across people', () {
    final t = computeTotals([
      {Currency.usd: -10000},
      {Currency.usd: -20000},
      {Currency.usd: 5000},
    ]);
    expect(t.owedToYou[Currency.usd], 30000);
    expect(t.youOwe[Currency.usd], 5000);
  });
  test('currencies are separate and zero balances are ignored', () {
    final t = computeTotals([
      {Currency.irt: -5000000, Currency.afn: 0},
      {Currency.afn: 1250},
    ]);
    expect(t.owedToYou.keys, [Currency.irt]);
    expect(t.youOwe.keys, [Currency.afn]);
  });
}

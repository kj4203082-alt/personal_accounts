import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/data/models/balance.dart';
import 'package:personal_accounts/data/models/enums.dart';
BalanceInput entry(
  TxType type,
  Currency currency,
  int amount, {
  int commission = 0,
}) =>
    (
      type: type,
      currency: currency,
      amount: amount,
      commission: commission,
      voided: false,
    );
void main() {
  test('receive 1000 USD with 20 USD commission: credit 980 USD', () {
    final r = computeBalances([
      entry(TxType.receive, Currency.usd, 100000, commission: 2000),
    ]);
    expect(r[Currency.usd], 98000);
  });
  test('give 1000 USD with 20 USD commission: owes 1020 USD', () {
    final r = computeBalances([
      entry(TxType.give, Currency.usd, 100000, commission: 2000),
    ]);
    expect(r[Currency.usd], -102000);
  });
  test('commission is charged in the currency of the entry only', () {
    final r = computeBalances([
      entry(TxType.receive, Currency.irt, 5000000, commission: 1000),
      entry(TxType.receive, Currency.afn, 1000),
    ]);
    expect(r[Currency.irt], 4999000);
    expect(r[Currency.afn], 1000);
  });
  test('zero commission changes nothing', () {
    final r = computeBalances([
      entry(TxType.receive, Currency.afn, 1000),
      entry(TxType.give, Currency.afn, 400),
    ]);
    expect(r[Currency.afn], 600);
  });
}

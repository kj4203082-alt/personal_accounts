import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/data/models/balance.dart';
import 'package:personal_accounts/data/models/enums.dart';

BalanceInput entry(
  TxType type,
  Currency currency,
  int amount, {
  int commission = 0,
  bool voided = false,
}) =>
    (
      type: type,
      currency: currency,
      amount: amount,
      commission: commission,
      voided: voided,
    );

void main() {
  test('بدون تراکنش، بیلانس خالی است', () {
    expect(computeBalances([]), isEmpty);
  });

  test('رسید ۱۰۰۰ دالر و برد ۳۰۰ دالر: ۷۰۰ دالر طلب', () {
    final result = computeBalances([
      entry(TxType.receive, Currency.usd, 100000), 
      entry(TxType.give, Currency.usd, 30000), 
    ]);
    expect(result[Currency.usd], 70000);
  });

  test('برد بیشتر از رسید: بیلانس منفی (قرضدار)', () {
    final result = computeBalances([
      entry(TxType.receive, Currency.usd, 30000),
      entry(TxType.give, Currency.usd, 100000),
    ]);
    expect(result[Currency.usd], -70000);
  });

  test('هر پول جدا حساب می‌شود', () {
    final result = computeBalances([
      entry(TxType.receive, Currency.irt, 5000000),
      entry(TxType.give, Currency.afn, 200000),
    ]);
    expect(result[Currency.irt], 5000000);
    expect(result[Currency.afn], -200000);
    expect(result.containsKey(Currency.usd), isFalse);
  });

  test('ردیف باطل‌شده حساب نمی‌شود', () {
    final result = computeBalances([
      entry(TxType.receive, Currency.afn, 1000),
      entry(TxType.receive, Currency.afn, 9999, voided: true),
    ]);
    expect(result[Currency.afn], 1000);
  });

  test('رسید و برد برابر: بیلانس صفر', () {
    final result = computeBalances([
      entry(TxType.receive, Currency.eur, 2500),
      entry(TxType.give, Currency.eur, 2500),
    ]);
    expect(result[Currency.eur], 0);
  });
}
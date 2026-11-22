import 'enums.dart';

/// آنچه برای حساب‌کردن از هر رسید یا برد لازم است.
typedef BalanceInput = ({
  TxType type,
  Currency currency,
  int amount,
  bool voided,
});

/// بیلانس هر پول، به کوچک‌ترین واحد آن پول.
///
/// بیلانس = جمع رسیدها − جمع بردها.
/// مثبت: شخص طلب دارد. منفی: شخص قرضدار است.
/// ردیف‌های باطل‌شده حساب نمی‌شوند.
Map<Currency, int> computeBalances(Iterable<BalanceInput> entries) {
  final result = <Currency, int>{};
  for (final e in entries) {
    if (e.voided) continue;
    final signed = e.type == TxType.receive ? e.amount : -e.amount;
    result[e.currency] = (result[e.currency] ?? 0) + signed;
  }
  return result;
}
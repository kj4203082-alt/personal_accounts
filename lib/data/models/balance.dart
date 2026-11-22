import 'enums.dart';

typedef BalanceInput = ({
  TxType type,
  Currency currency,
  int amount,
  int commission,
  bool voided,
});

Map<Currency, int> computeBalances(Iterable<BalanceInput> entries) {
  final result = <Currency, int>{};
  for (final e in entries) {
    if (e.voided) continue;
    final signed = e.type == TxType.receive ? e.amount : -e.amount;
    // Commission is always charged to the person.
    result[e.currency] = (result[e.currency] ?? 0) + signed - e.commission;
  }
  return result;
}
import 'enums.dart';
/// Totals of one section per currency (smallest unit, always positive).
class SectionTotals {
  const SectionTotals({required this.owedToYou, required this.youOwe});
  /// Money people owe you (sum of the debts of people).
  final Map<Currency, int> owedToYou;
  /// Money you owe people (sum of the credits of people).
  final Map<Currency, int> youOwe;
}
/// A person balance is positive when the person has a credit (you owe the
/// person) and negative when the person owes you.
SectionTotals computeTotals(Iterable<Map<Currency, int>> personBalances) {
  final owedToYou = <Currency, int>{};
  final youOwe = <Currency, int>{};
  for (final balances in personBalances) {
    balances.forEach((currency, value) {
      if (value < 0) {
        owedToYou[currency] = (owedToYou[currency] ?? 0) - value;
      } else if (value > 0) {
        youOwe[currency] = (youOwe[currency] ?? 0) + value;
      }
    });
  }
  return SectionTotals(owedToYou: owedToYou, youOwe: youOwe);
}

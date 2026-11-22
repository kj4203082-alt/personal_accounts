import 'package:flutter/material.dart';
import '../../core/strings.dart';
import '../../core/utils/money_format.dart';
import '../../data/models/enums.dart';
/// One line per currency with a non-zero balance.
/// Credit uses the primary color, debt uses the error color.
class BalanceLines extends StatelessWidget {
  const BalanceLines({super.key, required this.balances, this.large = false});
  final Map<Currency, int> balances;
  final bool large;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final base = large ? theme.textTheme.titleLarge : theme.textTheme.bodyLarge;
    final lines = <Widget>[];
    for (final c in Currency.values) {
      final b = balances[c] ?? 0;
      if (b == 0) continue;
      lines.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Text(
            formatBalance(b, c),
            style: base?.copyWith(
              fontWeight: FontWeight.w700,
              color: b > 0 ? scheme.primary : scheme.error,
            ),
          ),
        ),
      );
    }
    if (lines.isEmpty) {
      return Text(Strings.zeroBalance, style: base);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: lines,
    );
  }
}

import 'package:flutter/material.dart';

import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/money_colors.dart';
import '../../core/utils/money_format.dart';
import '../../data/models/enums.dart';

/// One line per currency with a non-zero balance: green for credit (طلب),
/// red for debt (قرضدار).
class BalanceLines extends StatelessWidget {
  const BalanceLines({
    super.key,
    required this.balances,
    this.large = false,
    this.alignEnd = false,
  });

  final Map<Currency, int> balances;
  final bool large;

  /// Aligns the lines to the end side (left in RTL), e.g. in list rows.
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final base = large
        ? theme.textTheme.titleLarge?.copyWith(fontSize: 21)
        : theme.textTheme.bodyLarge?.copyWith(fontSize: 14.5);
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
              color: scheme.ofBalance(b),
            ),
          ),
        ),
      );
    }
    if (lines.isEmpty) {
      return Text(
        Strings.zeroBalance,
        style: base?.copyWith(color: AppColors.textMuted),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: lines,
    );
  }
}

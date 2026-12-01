import 'package:flutter/material.dart';

import '../../core/home_strings.dart';
import '../../core/theme/money_colors.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/utils/date_format.dart';
import '../../core/utils/money_format.dart';
import '../../core/utils/persian_digits.dart';
import '../../data/journal_repository.dart';
import '../../data/models/enums.dart';

/// One row of the daily journal; also used for today's work on the home page.
class JournalTile extends StatelessWidget {
  const JournalTile({super.key, required this.item});
  final JournalItem item;

  @override
  Widget build(BuildContext context) {
    final e = item.entry;
    final isReceive = e.type == TxType.receive;
    final color = Theme.of(context).colorScheme.ofTx(e.type);
    final sectionName =
        e.section == Section.hawala ? HomeStrings.hawala : HomeStrings.khoraka;
    return TxRow(
      type: e.type,
      title: item.personName,
      amount: formatMoney(e.amount, e.currency),
      voided: e.voided,
      voidedLabel: HomeStrings.voided,
      pills: [
        MetaPill(
          isReceive ? HomeStrings.receive : HomeStrings.give,
          color: color,
        ),
        MetaPill(
          sectionName,
          icon: e.section == Section.hawala
              ? Icons.currency_exchange_rounded
              : Icons.storefront_rounded,
        ),
        MetaPill(
          '${HomeStrings.docNo} ${toPersianDigits(e.docNo.toString())}',
        ),
        MetaPill(timeFa(e.occurredAt), icon: Icons.schedule_rounded),
      ],
      details: [
        if (e.commission > 0)
          '${HomeStrings.commission}: ${formatMoney(e.commission, e.currency)}',
        e.description,
      ],
    );
  }
}

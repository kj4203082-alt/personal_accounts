import 'package:flutter/material.dart';
import '../../core/home_strings.dart';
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
    final sectionName =
        e.section == Section.hawala ? HomeStrings.hawala : HomeStrings.khoraka;
    final meta = '$sectionName  |  ${HomeStrings.docNo} '
        '${toPersianDigits(e.docNo.toString())}  |  ${timeFa(e.occurredAt)}';
    final lines = <String>[
      item.personName,
      meta,
      if (e.commission > 0)
        '${HomeStrings.commission}: ${formatMoney(e.commission, e.currency)}',
      if (e.description.isNotEmpty) e.description,
    ];
    return ListTile(
      leading: CircleAvatar(
        child: Icon(isReceive ? Icons.south_west : Icons.north_east),
      ),
      title: Text(
        '${isReceive ? HomeStrings.receive : HomeStrings.give}: '
        '${formatMoney(e.amount, e.currency)}',
        style: e.voided
            ? const TextStyle(decoration: TextDecoration.lineThrough)
            : null,
      ),
      subtitle: Text(lines.join('\n')),
      isThreeLine: lines.length > 2,
      trailing: e.voided ? const Text(HomeStrings.voided) : null,
    );
  }
}

import '../../data/ledger_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';
import '../../core/strings.dart';
import '../../core/utils/date_format.dart';
import '../../core/utils/money_format.dart';
import '../../core/utils/persian_digits.dart';
import '../../core/whatsapp_strings.dart';
import '../../data/models/enums.dart';
import '../../data/providers.dart';
import '../reports/person_report.dart';
import 'balance_lines.dart';
import 'section_config.dart';

Future<void> _editPhone(
  BuildContext context,
  WidgetRef ref,
  int personId,
  String? current,
) async {
  final controller = TextEditingController(text: current ?? '');
  final result = await showDialog<String?>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text(WhatsappStrings.phone),
      content: TextField(
        controller: controller,
        keyboardType: TextInputType.phone,
        autofocus: true,
        decoration: const InputDecoration(hintText: WhatsappStrings.phoneHint),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text(WhatsappStrings.cancel),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.pop(dialogContext, controller.text.trim()),
          child: const Text(WhatsappStrings.savePhone),
        ),
      ],
    ),
  );
  if (result == null) return;
  await ref
      .read(ledgerRepositoryProvider)
      .updatePhone(personId, result.isEmpty ? null : result);
}

Future<void> _confirmVoid(
  BuildContext context,
  WidgetRef ref,
  int entryId,
) async {
  final reasonController = TextEditingController();
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('باطل کردن این ثبت؟'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('این ثبت از حساب کم می‌شود ولی برای همیشه پاک نمی‌شود.'),
          const SizedBox(height: 12),
          TextField(
            controller: reasonController,
            decoration: const InputDecoration(
              labelText: 'دلیل (اختیاری)',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('انصراف'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('باطل کن'),
        ),
      ],
    ),
  );
  if (confirmed != true) return;
  await ref.read(ledgerRepositoryProvider).voidEntry(
        entryId,
        reason: reasonController.text.trim().isEmpty
            ? null
            : reasonController.text.trim(),
      );
}

class PersonPage extends ConsumerWidget {
  const PersonPage({super.key, required this.config, required this.personId});
  final SectionConfig config;
  final int personId;

  Future<void> _printReport(
    WidgetRef ref,
    PersonSummary summary,
  ) async {
    final entries =
        await ref.read(ledgerRepositoryProvider).watchEntriesOf(personId).first;
    final profile =
        await ref.read(profileRepositoryProvider).getProfile(config.section);
    final bytes = await buildPersonReport(
      personName: summary.person.name,
      section: config.section,
      entries: entries,
      balances: summary.balances,
      profile: profile,
    );
    await Printing.layoutPdf(onLayout: (format) => bytes);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaries = ref.watch(personSummariesProvider(config.section));
    return summaries.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(body: Center(child: Text('$e'))),
      data: (list) {
        final summary = list.where((s) => s.person.id == personId).firstOrNull;
        if (summary == null) {
          return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
        }
        final phone = summary.person.phone;
        return Scaffold(
          appBar: AppBar(
            title: Text(summary.person.name),
            actions: [
              IconButton(
                tooltip: 'گزارش',
                icon: const Icon(Icons.picture_as_pdf_outlined),
                onPressed: () => _printReport(ref, summary),
              ),
            ],
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Row(
                  children: [
                    const Icon(Icons.call, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        (phone != null && phone.isNotEmpty)
                            ? phone
                            : WhatsappStrings.noPhone,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit, size: 18),
                      onPressed: () =>
                          _editPhone(context, ref, personId, phone),
                    ),
                  ],
                ),
              ),
              Card(
                margin: const EdgeInsets.all(12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        Strings.balance,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      BalanceLines(balances: summary.balances, large: true),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: () => context.push(
                          '${config.basePath}/entry?personId=$personId&type=receive',
                        ),
                        child: const Text(Strings.receive),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.tonal(
                        onPressed: () => context.push(
                          '${config.basePath}/entry?personId=$personId&type=give',
                        ),
                        child: const Text(Strings.give),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    Strings.history,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
              ),
              Expanded(child: _History(personId: personId)),
            ],
          ),
        );
      },
    );
  }
}

class _History extends ConsumerWidget {
  const _History({required this.personId});
  final int personId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(personEntriesProvider(personId));
    return entries.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('$e')),
      data: (list) {
        if (list.isEmpty) {
          return Center(child: Text(Strings.noHistory));
        }
        return ListView.separated(
          padding: const EdgeInsets.only(bottom: 24),
          itemCount: list.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, i) {
            final e = list[i];
            final isReceive = e.type == TxType.receive;
            final style = e.voided
                ? const TextStyle(decoration: TextDecoration.lineThrough)
                : null;
            final meta =
                '${Strings.docNo} ${toPersianDigits(e.docNo.toString())}'
                '  |  ${jalaliDate(e.occurredAt)}  ${timeFa(e.occurredAt)}'
                '\n${gregorianDate(e.occurredAt)}'
                '${e.commission > 0 ? '  |  ${Strings.commission}: ${formatMoney(e.commission, e.currency)}' : ''}';
            return ListTile(
              leading: CircleAvatar(
                child: Icon(isReceive ? Icons.south_west : Icons.north_east),
              ),
              title: Text(
                '${isReceive ? Strings.receive : Strings.give}: '
                '${formatMoney(e.amount, e.currency)}',
                style: style,
              ),
              subtitle: Text(
                e.description.isEmpty ? meta : '$meta\n${e.description}',
              ),
              isThreeLine: true,
              trailing: e.voided
                  ? const Text(Strings.voided)
                  : IconButton(
                      icon: const Icon(Icons.delete_outline, size: 20),
                      tooltip: 'باطل کردن',
                      onPressed: () => _confirmVoid(context, ref, e.id),
                    ),
            );
          },
        );
      },
    );
  }
}
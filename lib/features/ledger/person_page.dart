import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/money_colors.dart';
import '../../core/widgets/app_widgets.dart';
import '../../data/database/app_database.dart';
import '../../core/utils/date_format.dart';
import '../../core/utils/money_format.dart';
import '../../core/utils/persian_digits.dart';
import '../../core/whatsapp_strings.dart';
import '../../data/models/enums.dart';
import '../../data/providers.dart';
import '../reports/share_report.dart';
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
          onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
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
          style: FilledButton.styleFrom(backgroundColor: AppColors.debt),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('باطل کن'),
        ),
      ],
    ),
  );
  if (confirmed != true) return;
  await ref
      .read(ledgerRepositoryProvider)
      .voidEntry(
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaries = ref.watch(personSummariesProvider(config.section));
    return summaries.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(body: Center(child: Text('$e'))),
      data: (list) {
        final summary = list.where((s) => s.person.id == personId).firstOrNull;
        if (summary == null) {
          return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
        }
        final phone = summary.person.phone;
        final theme = Theme.of(context);
        return Scaffold(
          appBar: AppBar(
            title: Text(summary.person.name),
            actions: [
              IconButton(
                tooltip: 'گزارش PDF',
                icon: const Icon(Icons.picture_as_pdf_rounded),
                onPressed: () =>
                    sharePersonReport(context, ref, config.section, summary),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.xs,
              AppSpace.page,
              AppSpace.xxl,
            ),
            children: [
              // Person and balance.
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        PersonAvatar(name: summary.person.name, size: 56),
                        const SizedBox(width: AppSpace.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                summary.person.name,
                                style: theme.textTheme.titleLarge,
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.call_rounded,
                                    size: 15,
                                    color: AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      (phone != null && phone.isNotEmpty)
                                          ? toPersianDigits(phone)
                                          : WhatsappStrings.noPhone,
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        IconButton.filledTonal(
                          tooltip: WhatsappStrings.phone,
                          icon: const Icon(Icons.edit_rounded, size: 20),
                          onPressed: () =>
                              _editPhone(context, ref, personId, phone),
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: AppSpace.lg),
                      child: Divider(),
                    ),
                    Text(Strings.balance, style: theme.textTheme.titleSmall),
                    const SizedBox(height: AppSpace.sm),
                    BalanceLines(balances: summary.balances, large: true),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.md),

              // Receive / give.
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: theme.colorScheme.credit,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.south_west_rounded),
                      onPressed: () => context.push(
                        '${config.basePath}/entry?personId=$personId&type=receive',
                      ),
                      label: const Text(Strings.receive),
                    ),
                  ),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: theme.colorScheme.debt,
                        foregroundColor: theme.colorScheme.onError,
                      ),
                      icon: const Icon(Icons.north_east_rounded),
                      onPressed: () => context.push(
                        '${config.basePath}/entry?personId=$personId&type=give',
                      ),
                      label: const Text(Strings.give),
                    ),
                  ),
                ],
              ),

              const SectionTitle(Strings.history, icon: Icons.history_rounded),
              _History(personId: personId, config: config),
            ],
          ),
        );
      },
    );
  }
}

class _History extends ConsumerWidget {
  const _History({required this.personId, required this.config});
  final int personId;
  final SectionConfig config;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(personEntriesProvider(personId));
    return entries.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('$e')),
      data: (list) {
        if (list.isEmpty) {
          return const AppCard(
            child: EmptyState(
              icon: Icons.receipt_long_rounded,
              message: Strings.noHistory,
            ),
          );
        }
        return AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < list.length; i++) ...[
                if (i > 0) const Divider(indent: 72),
                _HistoryRow(entry: list[i], personId: personId, config: config),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _HistoryRow extends ConsumerWidget {
  const _HistoryRow({
    required this.entry,
    required this.personId,
    required this.config,
  });

  final LedgerEntry entry;
  final int personId;
  final SectionConfig config;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = entry;
    final isReceive = e.type == TxType.receive;
    final color = Theme.of(context).colorScheme.ofTx(e.type);
    return TxRow(
      type: e.type,
      title: isReceive ? Strings.receive : Strings.give,
      amount: formatMoney(e.amount, e.currency),
      voided: e.voided,
      voidedLabel: Strings.voided,
      pills: [
        MetaPill(
          '${Strings.docNo} ${toPersianDigits(e.docNo.toString())}',
          color: color,
        ),
        if (e.referenceNo.trim().isNotEmpty)
          MetaPill('نمبر دستی: ${toPersianDigits(e.referenceNo.trim())}'),
        MetaPill(
          '${jalaliDate(e.occurredAt)}  ${timeFa(e.occurredAt)}',
          icon: Icons.event_rounded,
        ),
      ],
      details: [
        gregorianDate(e.occurredAt),
        if (e.location.trim().isNotEmpty) 'مکان: ${e.location.trim()}',
        if (e.commission > 0)
          '${Strings.commission}: ${formatMoney(e.commission, e.currency)}',
        e.description,
      ],
      trailing: e.voided
          ? null
          : PopupMenuButton<String>(
              tooltip: 'عملیات',
              icon: const Icon(Icons.more_vert_rounded),
              onSelected: (action) {
                if (action == 'edit') {
                  context.push(
                    '${config.basePath}/entry?personId=$personId&type=${e.type == TxType.give ? 'give' : 'receive'}&entryId=${e.id}',
                  );
                } else {
                  _confirmVoid(context, ref, e.id);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'edit',
                  child: ListTile(
                    leading: Icon(Icons.edit_outlined),
                    title: Text('ویرایش'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                PopupMenuItem(
                  value: 'void',
                  child: ListTile(
                    leading: Icon(Icons.block_rounded, color: AppColors.debt),
                    title: Text(
                      'باطل کردن',
                      style: TextStyle(color: AppColors.debt),
                    ),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import '../../core/card_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/money_colors.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/utils/date_format.dart';
import '../../core/utils/date_range_dialog.dart';
import '../../core/utils/money_format.dart';
import '../../core/utils/persian_digits.dart';
import '../../data/card_repository.dart';
import '../../data/models/enums.dart';
import '../../data/providers.dart';
import '../reports/card_report.dart';

/// Asks for confirmation (and an optional reason) and voids a card entry.
Future<void> _confirmVoidCard(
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
          const Text('این ثبت از مجموع کم می‌شود ولی برای همیشه پاک نمی‌شود.'),
          const SizedBox(height: 12),
          TextField(
            controller: reasonController,
            decoration: const InputDecoration(labelText: 'دلیل (اختیاری)'),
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
  final reason = reasonController.text.trim();
  await ref
      .read(cardRepositoryProvider)
      .voidEntry(entryId, reason: reason.isEmpty ? null : reason);
}

/// Asks for confirmation and permanently deletes a voided card entry.
Future<void> _confirmDeleteCard(
  BuildContext context,
  WidgetRef ref,
  int entryId,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('حذف کامل این ثبت؟'),
      content: const Text(
        'این ثبت باطل‌شده با همهٔ مشخصاتش برای همیشه پاک می‌شود '
        'و دیگر در لیست و گزارش PDF دیده نمی‌شود. این کار برگشت ندارد.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('انصراف'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.debt),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('حذف کن'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  var deleted = false;
  try {
    deleted = await ref.read(cardRepositoryProvider).deleteVoidedEntry(entryId);
  } catch (_) {
    deleted = false;
  }
  messenger.showSnackBar(
    SnackBar(content: Text(deleted ? 'ثبت حذف شد.' : 'حذف انجام نشد.')),
  );
}

class CardListPage extends ConsumerWidget {
  const CardListPage({super.key, this.groupId = 1});
  final int groupId;
  Future<void> _exportPdf(
    BuildContext context,
    List<CardEntryRow> entries,
  ) async {
    final range = await showJalaliDateRangeDialog(context);
    if (range == null || !context.mounted) return;
    final filteredEntries = entries.where((row) {
      final date = row.entry.occurredAt;
      return !date.isBefore(range.start) && date.isBefore(range.end);
    }).toList();
    if (filteredEntries.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('در این بازه معامله‌ای ثبت نشده است.')),
      );
      return;
    }
    try {
      // The card reader belongs to the exchange (صرافی) business.
      final profile = await ProviderScope.containerOf(context, listen: false)
          .read(profileRepositoryProvider)
          .getProfile(Section.hawala);
      final bytes = await buildCardReport(
        rows: filteredEntries,
        groupId: groupId,
        periodStart: range.start,
        periodEnd: range.end,
        profile: profile,
      );
      final date = jalaliDateAscii(DateTime.now()).replaceAll('/', '-');
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'card_reader_group_${groupId}_$date.pdf',
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('خطا در ساخت PDF: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(cardEntriesProvider(groupId));
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(groupId == 1 ? 'ثبت‌های بخش اول' : 'ثبت‌های بخش دوم'),
        actions: [
          entries.when(
            data: (list) => IconButton(
              tooltip: 'خروجی PDF',
              icon: const Icon(Icons.picture_as_pdf_rounded),
              onPressed: list.isEmpty ? null : () => _exportPdf(context, list),
            ),
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
          ),
        ],
      ),
      body: entries.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) {
          if (list.isEmpty) {
            return const EmptyState(
              icon: Icons.credit_card_rounded,
              message: CardStrings.noEntries,
            );
          }
          final total = list.first.runningTotal;
          final active = list.where((r) => !r.entry.voided).length;
          return Directionality(
            textDirection: TextDirection.rtl,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.page,
                AppSpace.xs,
                AppSpace.page,
                96,
              ),
              children: [
                HeroCard(
                  child: Row(
                    children: [
                      const AppLogo(size: 48, onDark: true),
                      const SizedBox(width: AppSpace.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'مجموع کیش‌اوت',
                              style: TextStyle(
                                fontSize: 13.5,
                                color: Colors.white70,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              formatMoney(total, Currency.afn),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 22,
                              ),
                            ),
                          ],
                        ),
                      ),
                      MetaPill(
                        '${toPersianDigits(active.toString())} ثبت',
                        color: Colors.white,
                      ),
                    ],
                  ),
                ),
                const SectionTitle(
                  'لیست معاملات',
                  icon: Icons.table_rows_rounded,
                ),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowHeight: 48,
                      dataRowMinHeight: 56,
                      dataRowMaxHeight: 72,
                      horizontalMargin: AppSpace.lg,
                      columnSpacing: 22,
                      columns: const [
                        DataColumn(label: Text('شماره سند')),
                        DataColumn(label: Text('شماره کارت')),
                        DataColumn(label: Text('نام دارنده کارت')),
                        DataColumn(label: Text('نام پدر')),
                        DataColumn(label: Text('مکان و آدرس')),
                        DataColumn(label: Text('مبلغ')),
                        DataColumn(label: Text('تاریخ')),
                        DataColumn(label: Text('توضیحات')),
                        DataColumn(label: Text('باقیمانده')),
                        DataColumn(label: Text('وضعیت')),
                        DataColumn(label: Text('عملیات')),
                      ],
                      rows: list.map((row) {
                        final e = row.entry;
                        return DataRow(
                          cells: [
                            DataCell(
                              MetaPill(toPersianDigits(e.docNo.toString())),
                            ),
                            DataCell(Text(toPersianDigits(e.cardNo))),
                            DataCell(
                              Text(
                                e.holderName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            DataCell(Text(e.fatherName)),
                            DataCell(Text(e.location)),
                            DataCell(
                              Text(
                                formatMoney(e.amount, Currency.afn),
                                style: TextStyle(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            DataCell(
                              Text(
                                '${jalaliDate(e.occurredAt)}  ${timeFa(e.occurredAt)}\n${gregorianDate(e.occurredAt)}',
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                            DataCell(Text(e.description)),
                            DataCell(
                              Text(
                                formatMoney(row.runningTotal, Currency.afn),
                                style: TextStyle(
                                  color: scheme.credit,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            DataCell(
                              e.voided
                                  ? const MetaPill(
                                      'باطل شده',
                                      icon: Icons.block,
                                      color: AppColors.textSecondary,
                                    )
                                  : const MetaPill(
                                      'فعال',
                                      icon: Icons.check_circle_rounded,
                                      color: AppColors.credit,
                                    ),
                            ),
                            DataCell(
                              e.voided
                                  // A voided entry can only be deleted.
                                  ? IconButton.filledTonal(
                                      tooltip: 'حذف ثبت',
                                      color: AppColors.debt,
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 18,
                                      ),
                                      onPressed: () =>
                                          _confirmDeleteCard(context, ref, e.id),
                                    )
                                  : Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton.filledTonal(
                                          tooltip: 'ویرایش ثبت',
                                          icon: const Icon(
                                            Icons.edit_rounded,
                                            size: 18,
                                          ),
                                          onPressed: () => context.push(
                                            '/cardreader/entry',
                                            extra: e,
                                          ),
                                        ),
                                        const SizedBox(width: AppSpace.xs),
                                        IconButton.filledTonal(
                                          tooltip: 'باطل کردن ثبت',
                                          color: AppColors.debt,
                                          icon: const Icon(
                                            Icons.block_rounded,
                                            size: 18,
                                          ),
                                          onPressed: () => _confirmVoidCard(
                                            context,
                                            ref,
                                            e.id,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/cardreader/entry?groupId=$groupId'),
        icon: const Icon(Icons.add_rounded),
        label: const Text(CardStrings.newEntry),
      ),
    );
  }
}

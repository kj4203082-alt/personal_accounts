import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import '../../data/ledger_repository.dart';
import '../../data/providers.dart';
import '../reports/share_report.dart';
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

/// Asks before permanently deleting the whole person (details and every
/// entry). Only possible when all of the person's entries are voided.
Future<void> _confirmDeletePerson(
  BuildContext context,
  WidgetRef ref,
  SectionConfig config,
  int personId,
) async {
  final repo = ref.read(ledgerRepositoryProvider);
  final active = await repo.activeEntryCount(personId);
  if (!context.mounted) return;
  if (active > 0) {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('حذف ممکن نیست'),
        content: Text(
          'این مشتری هنوز ${toPersianDigits(active.toString())} ثبت فعال دارد. '
          'اول همهٔ ثبت‌های او را باطل کنید، بعد می‌توانید مشتری را حذف کنید.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('باشه'),
          ),
        ],
      ),
    );
    return;
  }
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('حذف کامل این مشتری؟'),
      content: const Text(
        'این مشتری با همهٔ مشخصات و همهٔ ثبت‌هایش برای همیشه پاک می‌شود '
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
  // Leave the profile first, then delete, so the page never shows a
  // person that no longer exists.
  final router = GoRouter.of(context);
  final messenger = ScaffoldMessenger.of(context);
  router.go(config.basePath);
  var deleted = false;
  try {
    deleted = await repo.deletePersonIfAllVoided(personId);
  } catch (_) {
    deleted = false;
  }
  messenger.showSnackBar(
    SnackBar(
      content: Text(deleted ? 'مشتری حذف شد.' : 'حذف مشتری انجام نشد.'),
    ),
  );
}

/// «حذف مشتری» at the bottom of the profile, shown only when the customer
/// has no active entry (all voided, or no entries at all), so customers
/// without a voided row to open can be deleted too.
class _DeletePersonButton extends ConsumerWidget {
  const _DeletePersonButton({required this.config, required this.personId});
  final SectionConfig config;
  final int personId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(personEntriesProvider(personId)).value;
    if (entries == null || entries.any((e) => !e.voided)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.lg),
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.debt,
          side: const BorderSide(color: AppColors.debt),
        ),
        icon: const Icon(Icons.delete_outline_rounded),
        label: const Text('حذف مشتری'),
        onPressed: () => _confirmDeletePerson(context, ref, config, personId),
      ),
    );
  }
}

/// Customer profile: green header with avatar, name and the totals of what
/// the customer is owed (green) and owes (red), then the customer's details
/// as icon rows, the receive/give actions and the full history.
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
        final theme = Theme.of(context);
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: Scaffold(
            body: ListView(
              padding: EdgeInsets.zero,
              children: [
                _ProfileHeader(
                  summary: summary,
                  onShare: () =>
                      sharePersonReport(context, ref, config.section, summary),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.page,
                    AppSpace.lg,
                    AppSpace.page,
                    AppSpace.xxl,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ProfileDetails(
                        summary: summary,
                        config: config,
                        onEditPhone: () => _editPhone(
                          context,
                          ref,
                          personId,
                          summary.person.phone,
                        ),
                      ),
                      const SizedBox(height: AppSpace.lg),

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

                      const SectionTitle(
                        Strings.history,
                        icon: Icons.history_rounded,
                      ),
                      _History(personId: personId, config: config),
                      _DeletePersonButton(config: config, personId: personId),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Large green header with rounded bottom corners: back / title / PDF,
/// a round avatar with a white ring, the name, and one white stats bar with
/// the two totals (طلب green, بدهی red) split by a vertical divider.
class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.summary, required this.onShare});

  final PersonSummary summary;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final width = MediaQuery.sizeOf(context).width;
    // Scale the avatar with the phone width (≈ 86 at 360, ≈ 100 at 430).
    final avatar = (width * 0.235).clamp(80.0, 104.0);
    final name = summary.person.name;
    // Per currency: positive = the customer's credit (طلب),
    // negative = the customer's debt (بدهی). Currencies are never summed.
    final credit = <String>[
      for (final c in Currency.values)
        if ((summary.balances[c] ?? 0) > 0)
          formatMoney(summary.balances[c]!, c),
    ];
    final debt = <String>[
      for (final c in Currency.values)
        if ((summary.balances[c] ?? 0) < 0)
          formatMoney(summary.balances[c]!.abs(), c),
    ];

    const radius = BorderRadius.vertical(
      bottom: Radius.circular(AppRadius.xl + 6),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: AppColors.brand.withValues(alpha: 0.20),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: DecoratedBox(
          decoration: const BoxDecoration(gradient: AppColors.heroGradient),
          child: CustomPaint(
            painter: _HeaderCurvesPainter(
              rtl: Directionality.of(context) == TextDirection.rtl,
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpace.sm,
                top + AppSpace.xs,
                AppSpace.sm,
                AppSpace.xl,
              ),
              child: Column(
                children: [
                  // Top bar.
                  Row(
                    children: [
                      IconButton(
                        tooltip:
                            MaterialLocalizations.of(context).backButtonTooltip,
                        color: Colors.white,
                        icon: const BackButtonIcon(),
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                      const Expanded(
                        child: Text(
                          'پروفایل مشتری',
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'گزارش PDF',
                        color: Colors.white,
                        icon: const Icon(Icons.picture_as_pdf_rounded),
                        onPressed: onShare,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.sm),

                  // Round avatar with a white ring.
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.18),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: PersonAvatar(name: name, size: avatar),
                  ),
                  const SizedBox(height: AppSpace.md),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.lg,
                    ),
                    child: Text(
                      name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpace.xl),

                  // The two totals in one white bar.
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.sm,
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.10),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpace.md,
                      ),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _TotalTile(
                                label: 'مجموع طلب',
                                icon: Icons.south_west_rounded,
                                lines: credit,
                                color: AppColors.credit,
                                tint: AppColors.creditTint,
                              ),
                            ),
                            const VerticalDivider(
                              width: 1,
                              thickness: 1,
                              color: AppColors.outline,
                            ),
                            Expanded(
                              child: _TotalTile(
                                label: 'مجموع بدهی',
                                icon: Icons.north_east_rounded,
                                lines: debt,
                                color: AppColors.debt,
                                tint: AppColors.debtTint,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Large soft curves sweeping across the header, like the reference design.
/// Purely decorative; drawn on the trailing side of the header.
class _HeaderCurvesPainter extends CustomPainter {
  const _HeaderCurvesPainter({required this.rtl});
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // x measured from the trailing edge (left in RTL).
    double x(double fromEnd) => rtl ? fromEnd : w - fromEnd;
    final paint = Paint()..style = PaintingStyle.fill;

    paint.color = Colors.white.withValues(alpha: 0.07);
    canvas.drawCircle(Offset(x(w * 0.08), h * 0.30), h * 0.78, paint);

    paint.color = Colors.white.withValues(alpha: 0.06);
    canvas.drawCircle(Offset(x(-w * 0.05), h * 0.15), h * 0.55, paint);

    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withValues(alpha: 0.10);
    canvas.drawCircle(Offset(x(w * 1.02), h * 1.05), h * 0.62, paint);
  }

  @override
  bool shouldRepaint(_HeaderCurvesPainter old) => old.rtl != rtl;
}

/// One half of the totals bar: label with a tinted icon, then one line per
/// currency (or a dash when there is nothing).
class _TotalTile extends StatelessWidget {
  const _TotalTile({
    required this.label,
    required this.icon,
    required this.lines,
    required this.color,
    required this.tint,
  });

  final String label;
  final IconData icon;
  final List<String> lines;
  final Color color;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
                child: Icon(icon, size: 14, color: color),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          if (lines.isEmpty)
            const Text(
              '—',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.textMuted,
              ),
            )
          else
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                // Large amounts shrink instead of overflowing on 360px phones.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    line,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

/// The customer's details as icon rows: phone (editable), section,
/// account opened, number of entries and the last entry.
class _ProfileDetails extends ConsumerWidget {
  const _ProfileDetails({
    required this.summary,
    required this.config,
    required this.onEditPhone,
  });

  final PersonSummary summary;
  final SectionConfig config;
  final VoidCallback onEditPhone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final person = summary.person;
    final phone = person.phone;
    final hasPhone = phone != null && phone.isNotEmpty;
    final entries =
        ref.watch(personEntriesProvider(person.id)).value ?? const [];
    final active = entries.where((e) => !e.voided).toList();
    final last = active.isEmpty ? null : active.first.occurredAt;

    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: Column(
        children: [
          _InfoRow(
            icon: Icons.phone_iphone_rounded,
            label: WhatsappStrings.phone,
            value: hasPhone ? toPersianDigits(phone) : WhatsappStrings.noPhone,
            muted: !hasPhone,
            trailing: IconButton(
              tooltip: WhatsappStrings.phone,
              icon: const Icon(Icons.edit_rounded, size: 20),
              onPressed: onEditPhone,
            ),
          ),
          const Divider(indent: 64),
          _InfoRow(
            icon: config.section == Section.hawala
                ? Icons.currency_exchange_rounded
                : Icons.storefront_rounded,
            label: 'بخش',
            value: config.title,
          ),
          const Divider(indent: 64),
          _InfoRow(
            icon: Icons.event_available_rounded,
            label: 'تاریخ باز شدن حساب',
            value: jalaliDate(person.createdAt),
          ),
          const Divider(indent: 64),
          _InfoRow(
            icon: Icons.receipt_long_rounded,
            label: 'تعداد معاملات',
            value: toPersianDigits(active.length.toString()),
          ),
          if (last != null) ...[
            const Divider(indent: 64),
            _InfoRow(
              icon: Icons.schedule_rounded,
              label: 'آخرین معامله',
              value: '${jalaliDate(last)}  ${timeFa(last)}',
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.muted = false,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool muted;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.lg,
        vertical: AppSpace.md,
      ),
      child: Row(
        children: [
          TintIcon(icon: icon, size: 36),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: muted ? AppColors.textMuted : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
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
          // A voided entry can only be deleted for good.
          ? PopupMenuButton<String>(
              tooltip: 'عملیات',
              icon: const Icon(Icons.more_vert_rounded),
              onSelected: (_) =>
                  _confirmDeletePerson(context, ref, config, personId),
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    leading: Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.debt,
                    ),
                    title: Text(
                      'حذف مشتری',
                      style: TextStyle(color: AppColors.debt),
                    ),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            )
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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/home_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/day_label.dart';
import '../../core/utils/money_format.dart';
import '../../core/utils/persian_digits.dart';
import '../../core/widgets/app_widgets.dart';
import '../../data/home_providers.dart';
import '../../data/models/enums.dart';
import '../journal/journal_tile.dart';

/// Dashboard: today at a glance, totals of each section and today's work.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final entries = ref.watch(dayEntriesProvider(today));
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.page,
            AppSpace.md,
            AppSpace.page,
            AppSpace.xxl,
          ),
          children: [
            // Header: brand, date and settings.
            Row(
              children: [
                const AppLogo(size: 46),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('حساب و کتاب', style: theme.textTheme.titleLarge),
                      Text(dayLabel(today), style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: HomeStrings.settings,
                  icon: const Icon(Icons.settings_rounded),
                  onPressed: () => context.push('/settings'),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.xl),

            // Today's summary.
            HeroCard(
              child: entries.when(
                loading: () => const SizedBox(
                  height: 96,
                  child: Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
                ),
                error: (e, _) => Text('$e'),
                data: (list) {
                  final active = list.where((i) => !i.entry.voided);
                  final receives = active
                      .where((i) => i.entry.type == TxType.receive)
                      .length;
                  final gives =
                      active.where((i) => i.entry.type == TxType.give).length;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.today_rounded, size: 20),
                          const SizedBox(width: AppSpace.sm),
                          Text(
                            HomeStrings.todayWork,
                            style: theme.textTheme.titleMedium
                                ?.copyWith(color: Colors.white),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.lg),
                      Row(
                        children: [
                          _HeroStat(
                            label: 'تمام ثبت‌ها',
                            value: active.length,
                          ),
                          _HeroStat(
                            label: HomeStrings.receive,
                            value: receives,
                            icon: Icons.south_west_rounded,
                          ),
                          _HeroStat(
                            label: HomeStrings.give,
                            value: gives,
                            icon: Icons.north_east_rounded,
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),

            // Quick actions.
            const SizedBox(height: AppSpace.lg),
            Row(
              children: [
                Expanded(
                  child: _QuickAction(
                    icon: Icons.currency_exchange_rounded,
                    label: 'ثبت حواله',
                    onTap: () => context.push('/hawala/entry'),
                  ),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.shopping_basket_rounded,
                    label: 'ثبت خوراکه',
                    onTap: () => context.push('/khoraka/entry'),
                  ),
                ),
              ],
            ),

            // Totals per section.
            const SectionTitle(
              'خلاصهٔ حساب‌ها',
              icon: Icons.account_balance_rounded,
            ),
            const _SectionSummary(
              section: Section.hawala,
              title: HomeStrings.hawala,
              icon: Icons.currency_exchange_rounded,
            ),
            const SizedBox(height: AppSpace.md),
            const _SectionSummary(
              section: Section.khoraka,
              title: HomeStrings.khoraka,
              icon: Icons.storefront_rounded,
            ),

            // Today's entries.
            SectionTitle(
              HomeStrings.todayWork,
              icon: Icons.receipt_long_rounded,
              trailing: TextButton(
                onPressed: () => context.go('/journal'),
                child: const Text(HomeStrings.journal),
              ),
            ),
            entries.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Text('$e'),
              data: (list) {
                if (list.isEmpty) {
                  return const AppCard(
                    child: EmptyState(
                      icon: Icons.event_note_rounded,
                      message: HomeStrings.noTodayWork,
                    ),
                  );
                }
                return AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var i = 0; i < list.length; i++) ...[
                        if (i > 0) const Divider(indent: 72),
                        JournalTile(item: list[i]),
                      ],
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.label, required this.value, this.icon});

  final String label;
  final int value;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            toPersianDigits(value.toString()),
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              height: 1.1,
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: Colors.white70),
                const SizedBox(width: 2),
              ],
              Text(
                label,
                style: const TextStyle(fontSize: 13, color: Colors.white70),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.md,
        vertical: AppSpace.md,
      ),
      child: Row(
        children: [
          TintIcon(icon: icon, size: 38),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const Icon(Icons.add_rounded, color: AppColors.brand),
        ],
      ),
    );
  }
}

class _SectionSummary extends ConsumerWidget {
  const _SectionSummary({
    required this.section,
    required this.title,
    required this.icon,
  });

  final Section section;
  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totals = ref.watch(sectionTotalsProvider(section));
    return AppCard(
      onTap: () => context.go(section == Section.hawala ? '/hawala' : '/khoraka'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              TintIcon(icon: icon, size: 38),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const Icon(Icons.chevron_left_rounded, color: AppColors.textMuted),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          totals.when(
            loading: () => const LinearProgressIndicator(),
            error: (e, _) => Text('$e'),
            data: (t) => Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _TotalPanel(
                    label: HomeStrings.owedToYou,
                    amounts: t.owedToYou,
                    color: AppColors.credit,
                    tint: AppColors.creditTint,
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: _TotalPanel(
                    label: HomeStrings.youOwe,
                    amounts: t.youOwe,
                    color: AppColors.debt,
                    tint: AppColors.debtTint,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TotalPanel extends StatelessWidget {
  const _TotalPanel({
    required this.label,
    required this.amounts,
    required this.color,
    required this.tint,
  });

  final String label;
  final Map<Currency, int> amounts;
  final Color color;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final lines = [
      for (final c in Currency.values)
        if ((amounts[c] ?? 0) > 0) formatMoney(amounts[c]!, c),
    ];
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          if (lines.isEmpty)
            const Text(
              HomeStrings.none,
              style: TextStyle(color: AppColors.textMuted, fontSize: 15),
            )
          else
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  line,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: 15.5,
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

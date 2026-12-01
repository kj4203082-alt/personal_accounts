import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../data/ledger_repository.dart';
import '../../data/models/enums.dart';
import '../../data/providers.dart';
import '../ledger/balance_lines.dart';
import '../ledger/section_config.dart';
import 'share_report.dart';

/// Reports tab: every person of a section; tapping one builds the PDF of
/// their full account and opens the share sheet (WhatsApp).
class ReportsPage extends ConsumerStatefulWidget {
  const ReportsPage({super.key});

  @override
  ConsumerState<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends ConsumerState<ReportsPage> {
  SectionConfig _config = hawalaConfig;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final summaries = ref.watch(personSummariesProvider(_config.section));
    return Scaffold(
      appBar: AppBar(title: const Text(Strings.reports)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.xs,
              AppSpace.page,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Hint card.
                Container(
                  padding: const EdgeInsets.all(AppSpace.md),
                  decoration: BoxDecoration(
                    color: AppColors.brandTint,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        color: AppColors.brand,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(
                        child: Text(
                          Strings.reportsHelp,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: AppColors.brandDark),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                SegmentedButton<Section>(
                  showSelectedIcon: false,
                  segments: [
                    for (final c in sectionConfigs)
                      ButtonSegment(
                        value: c.section,
                        label: Text(c.title),
                        icon: Icon(
                          c.section == Section.hawala
                              ? Icons.currency_exchange_rounded
                              : Icons.storefront_rounded,
                        ),
                      ),
                  ],
                  selected: {_config.section},
                  onSelectionChanged: (s) => setState(() {
                    _config =
                        sectionConfigs.firstWhere((c) => c.section == s.first);
                  }),
                ),
                const SizedBox(height: AppSpace.md),
                SearchField(
                  hint: Strings.searchHint,
                  onChanged: (v) =>
                      setState(() => _query = normalizeName(v).toLowerCase()),
                ),
              ],
            ),
          ),
          Expanded(
            child: summaries.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('$e')),
              data: (list) {
                final shown = [
                  for (final s in list)
                    if (s.person.name.toLowerCase().contains(_query)) s,
                ];
                if (shown.isEmpty) {
                  return EmptyState(
                    icon: list.isEmpty
                        ? Icons.description_outlined
                        : Icons.search_off_rounded,
                    message: list.isEmpty ? Strings.noHistory : Strings.noResult,
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.page,
                    AppSpace.md,
                    AppSpace.page,
                    AppSpace.xxl,
                  ),
                  itemCount: shown.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpace.sm),
                  itemBuilder: (context, i) => _ReportTile(
                    section: _config.section,
                    summary: shown[i],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportTile extends ConsumerWidget {
  const _ReportTile({required this.section, required this.summary});

  final Section section;
  final PersonSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppCard(
      onTap: () => sharePersonReport(context, ref, section, summary),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.lg,
        vertical: AppSpace.md,
      ),
      child: Row(
        children: [
          PersonAvatar(name: summary.person.name),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  summary.person.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                BalanceLines(balances: summary.balances),
              ],
            ),
          ),
          const TintIcon(icon: Icons.ios_share_rounded, size: 40),
        ],
      ),
    );
  }
}

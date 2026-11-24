import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/home_strings.dart';
import '../../core/utils/day_label.dart';
import '../../core/utils/money_format.dart';
import '../../data/home_providers.dart';
import '../../data/models/enums.dart';
import '../journal/journal_tile.dart';
class HomePage extends ConsumerWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final entries = ref.watch(dayEntriesProvider(today));
    return Scaffold(
      appBar: AppBar(
        title: const Text(HomeStrings.home),
        actions: [
          IconButton(
            tooltip: HomeStrings.settings,
            icon: const Icon(Icons.settings),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const _SectionCard(
            section: Section.hawala,
            title: HomeStrings.hawala,
          ),
          const SizedBox(height: 8),
          const _SectionCard(
            section: Section.khoraka,
            title: HomeStrings.khoraka,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
            child: Text(
              '${HomeStrings.todayWork}  |  ${dayLabel(today)}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          entries.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('$e'),
            data: (list) {
              if (list.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(HomeStrings.noTodayWork),
                );
              }
              return Column(
                children: [
                  for (final item in list) JournalTile(item: item),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
class _SectionCard extends ConsumerWidget {
  const _SectionCard({required this.section, required this.title});
  final Section section;
  final String title;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final totals = ref.watch(sectionTotalsProvider(section));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            totals.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text('$e'),
              data: (t) => Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _TotalBlock(
                      label: HomeStrings.owedToYou,
                      amounts: t.owedToYou,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  Expanded(
                    child: _TotalBlock(
                      label: HomeStrings.youOwe,
                      amounts: t.youOwe,
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
class _TotalBlock extends StatelessWidget {
  const _TotalBlock({
    required this.label,
    required this.amounts,
    required this.color,
  });
  final String label;
  final Map<Currency, int> amounts;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lines = <Widget>[
      for (final c in Currency.values)
        if ((amounts[c] ?? 0) > 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text(
              formatMoney(amounts[c]!, c),
              style: theme.textTheme.bodyLarge
                  ?.copyWith(fontWeight: FontWeight.w700, color: color),
            ),
          ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.titleSmall),
        const SizedBox(height: 4),
        if (lines.isEmpty)
          Text(HomeStrings.none, style: theme.textTheme.bodyLarge)
        else
          ...lines,
      ],
    );
  }
}

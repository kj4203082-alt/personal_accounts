import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/home_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/day_label.dart';
import '../../core/widgets/app_widgets.dart';
import '../../data/home_providers.dart';
import 'journal_tile.dart';

class JournalPage extends ConsumerStatefulWidget {
  const JournalPage({super.key});
  @override
  ConsumerState<JournalPage> createState() => _JournalPageState();
}

class _JournalPageState extends ConsumerState<JournalPage> {
  late DateTime _day = _dateOnly(DateTime.now());
  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
  DateTime get _today => _dateOnly(DateTime.now());

  void _move(int days) {
    setState(() => _day = DateTime(_day.year, _day.month, _day.day + days));
  }

  Future<void> _pick() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2000),
      lastDate: _today,
      helpText: HomeStrings.pickDay,
    );
    if (picked != null) setState(() => _day = _dateOnly(picked));
  }

  @override
  Widget build(BuildContext context) {
    final isToday = !_day.isBefore(_today);
    final entries = ref.watch(dayEntriesProvider(_day));
    return Scaffold(
      appBar: AppBar(
        title: const Text(HomeStrings.journal),
        actions: [
          if (!isToday)
            TextButton(
              onPressed: () => setState(() => _day = _today),
              child: const Text(HomeStrings.today),
            ),
        ],
      ),
      body: Column(
        children: [
          // Day navigator.
          AppCard(
            margin: const EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.xs,
              AppSpace.page,
              AppSpace.md,
            ),
            padding: const EdgeInsets.all(AppSpace.sm),
            child: Row(
              children: [
                IconButton.filledTonal(
                  tooltip: HomeStrings.previousDay,
                  onPressed: () => _move(-1),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    onTap: _pick,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
                      child: Column(
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.calendar_month_rounded,
                                size: 18,
                                color: AppColors.brand,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                dayLabel(_day),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ],
                          ),
                          Text(
                            isToday ? HomeStrings.today : HomeStrings.pickDay,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: HomeStrings.nextDay,
                  onPressed: isToday ? null : () => _move(1),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
              ],
            ),
          ),
          Expanded(
            child: entries.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('$e')),
              data: (list) {
                if (list.isEmpty) {
                  return const EmptyState(
                    icon: Icons.event_busy_rounded,
                    message: HomeStrings.noEntriesDay,
                  );
                }
                return ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.page,
                    0,
                    AppSpace.page,
                    AppSpace.xxl,
                  ),
                  children: [
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          for (var i = 0; i < list.length; i++) ...[
                            if (i > 0) const Divider(indent: 72),
                            JournalTile(item: list[i]),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

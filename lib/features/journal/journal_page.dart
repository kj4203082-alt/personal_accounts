import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/home_strings.dart';
import '../../core/utils/day_label.dart';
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              children: [
                TextButton(
                  onPressed: () => _move(-1),
                  child: const Text(HomeStrings.previousDay),
                ),
                Expanded(
                  child: Center(
                    child: OutlinedButton.icon(
                      onPressed: _pick,
                      icon: const Icon(Icons.calendar_month),
                      label: Text(dayLabel(_day)),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: isToday ? null : () => _move(1),
                  child: const Text(HomeStrings.nextDay),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: entries.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('$e')),
              data: (list) {
                if (list.isEmpty) {
                  return const Center(child: Text(HomeStrings.noEntriesDay));
                }
                return ListView.separated(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) => JournalTile(item: list[i]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

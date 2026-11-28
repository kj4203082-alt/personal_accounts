import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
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
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: SegmentedButton<Section>(
              segments: [
                for (final c in sectionConfigs)
                  ButtonSegment(value: c.section, label: Text(c.title)),
              ],
              selected: {_config.section},
              onSelectionChanged: (s) => setState(() {
                _config = sectionConfigs.firstWhere((c) => c.section == s.first);
              }),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: Strings.searchHint,
                border: OutlineInputBorder(),
              ),
              onChanged: (v) =>
                  setState(() => _query = normalizeName(v).toLowerCase()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text(
              Strings.reportsHelp,
              style: Theme.of(context).textTheme.bodyMedium,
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
                  return Center(
                    child: Text(
                      list.isEmpty ? Strings.noHistory : Strings.noResult,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                  itemCount: shown.length,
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
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        title: Text(
          summary.person.name,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: BalanceLines(balances: summary.balances),
        ),
        trailing: const Icon(Icons.share),
        onTap: () => sharePersonReport(context, ref, section, summary),
      ),
    );
  }
}

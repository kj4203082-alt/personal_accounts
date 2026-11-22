import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/strings.dart';
import '../../data/ledger_repository.dart';
import '../../data/providers.dart';
import 'balance_lines.dart';
import 'section_config.dart';
class LedgerListPage extends ConsumerStatefulWidget {
  const LedgerListPage({super.key, required this.config});
  final SectionConfig config;
  @override
  ConsumerState<LedgerListPage> createState() => _LedgerListPageState();
}
class _LedgerListPageState extends ConsumerState<LedgerListPage> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final cfg = widget.config;
    final summaries = ref.watch(personSummariesProvider(cfg.section));
    return Scaffold(
      appBar: AppBar(title: Text(cfg.title)),
      body: Column(
        children: [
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
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        list.isEmpty ? Strings.noPeople : Strings.noResult,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                  itemCount: shown.length,
                  itemBuilder: (context, i) =>
                      _PersonTile(config: cfg, summary: shown[i]),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('${cfg.basePath}/entry'),
        icon: const Icon(Icons.add),
        label: const Text(Strings.newEntry),
      ),
    );
  }
}
class _PersonTile extends StatelessWidget {
  const _PersonTile({required this.config, required this.summary});
  final SectionConfig config;
  final PersonSummary summary;
  @override
  Widget build(BuildContext context) {
    final person = summary.person;
    return Card(
      child: InkWell(
        onTap: () => context.push('${config.basePath}/person/${person.id}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      person.name,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    BalanceLines(balances: summary.balances),
                  ],
                ),
              ),
              const Icon(Icons.chevron_left),
            ],
          ),
        ),
      ),
    );
  }
}

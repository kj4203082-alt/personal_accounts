import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/persian_digits.dart';
import '../../core/widgets/app_widgets.dart';
import '../../data/ledger_repository.dart';
import '../../data/providers.dart';
import 'balance_lines.dart';
import 'section_config.dart';

/// People of one section (hawala or khoraka) with their balances.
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
            padding: const EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.xs,
              AppSpace.page,
              AppSpace.sm,
            ),
            child: SearchField(
              hint: Strings.searchHint,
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
                  return EmptyState(
                    icon: list.isEmpty
                        ? Icons.person_add_alt_1_rounded
                        : Icons.search_off_rounded,
                    message: list.isEmpty ? Strings.noPeople : Strings.noResult,
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.page,
                    AppSpace.sm,
                    AppSpace.page,
                    96,
                  ),
                  itemCount: shown.length + 1,
                  separatorBuilder: (_, i) =>
                      SizedBox(height: i == 0 ? 0 : AppSpace.sm),
                  itemBuilder: (context, i) {
                    if (i == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(
                          bottom: AppSpace.sm,
                          right: 4,
                          left: 4,
                        ),
                        child: Text(
                          '${toPersianDigits(shown.length.toString())} حساب',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      );
                    }
                    return _PersonTile(config: cfg, summary: shown[i - 1]);
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('${cfg.basePath}/entry'),
        icon: const Icon(Icons.add_rounded),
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
    final phone = person.phone;
    return AppCard(
      onTap: () => context.push('${config.basePath}/person/${person.id}'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.lg,
        vertical: AppSpace.md,
      ),
      child: Row(
        children: [
          PersonAvatar(name: person.name),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        person.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    if (phone != null && phone.isNotEmpty) ...[
                      const SizedBox(width: AppSpace.sm),
                      MetaPill(
                        toPersianDigits(phone),
                        icon: Icons.call_rounded,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                BalanceLines(balances: summary.balances),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.xs),
          const Icon(Icons.chevron_left_rounded, color: AppColors.textMuted),
        ],
      ),
    );
  }
}

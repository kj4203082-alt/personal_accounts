import 'package:go_router/go_router.dart';

import '../../data/models/enums.dart';
import '../../features/hawala/hawala_page.dart';
import '../../features/home/home_page.dart';
import '../../features/journal/journal_page.dart';
import '../../features/khoraka/khoraka_page.dart';
import '../../features/ledger/entry_form_page.dart';
import '../../features/ledger/person_page.dart';
import '../../features/ledger/section_config.dart';
import '../../features/reports/reports_page.dart';
import '../../features/settings/settings_page.dart';
import '../../features/shell/main_shell.dart';

/// Entry form and person page for one section.
List<GoRoute> _sectionRoutes(SectionConfig cfg) => [
      GoRoute(
        path: '${cfg.basePath}/entry',
        builder: (c, s) => EntryFormPage(
          config: cfg,
          initialPersonId:
              int.tryParse(s.uri.queryParameters['personId'] ?? ''),
          initialType: s.uri.queryParameters['type'] == 'give'
              ? TxType.give
              : TxType.receive,
        ),
      ),
      GoRoute(
        path: '${cfg.basePath}/person/:id',
        builder: (c, s) => PersonPage(
          config: cfg,
          personId: int.parse(s.pathParameters['id']!),
        ),
      ),
    ];

final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => MainShell(shell: shell),
      branches: [
        StatefulShellBranch(routes: [
          GoRoute(path: '/', builder: (c, s) => const HomePage()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/hawala', builder: (c, s) => const HawalaPage()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/khoraka', builder: (c, s) => const KhorakaPage()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/journal', builder: (c, s) => const JournalPage()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/reports', builder: (c, s) => const ReportsPage()),
        ]),
      ],
    ),
    GoRoute(path: '/settings', builder: (c, s) => const SettingsPage()),
    for (final cfg in sectionConfigs) ..._sectionRoutes(cfg),
  ],
);

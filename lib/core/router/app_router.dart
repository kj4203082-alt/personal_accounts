import 'package:go_router/go_router.dart';
import '../../features/home/home_page.dart';
import '../../features/hawala/hawala_page.dart';
import '../../features/khoraka/khoraka_page.dart';
import '../../features/journal/journal_page.dart';
import '../../features/reports/reports_page.dart';
import '../../features/settings/settings_page.dart';
import '../../features/shell/main_shell.dart';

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
  ],
);
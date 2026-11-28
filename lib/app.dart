import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'data/providers.dart';
import 'features/lock/lock_page.dart';

/// After this long in the background the app asks for the PIN again.
/// Short trips (WhatsApp, gallery, Google sign-in) do not lock it.
const relockAfter = Duration(minutes: 2);

class App extends ConsumerStatefulWidget {
  const App({super.key});

  @override
  ConsumerState<App> createState() => _AppState();
}

class _AppState extends ConsumerState<App> with WidgetsBindingObserver {
  bool _locked = true;
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final pausedAt = _pausedAt;
      _pausedAt = null;
      if (!_locked &&
          pausedAt != null &&
          DateTime.now().difference(pausedAt) >= relockAfter) {
        setState(() => _locked = true);
      } else if (!_locked) {
        _autoBackup();
      }
    }
  }

  void _onUnlocked() {
    setState(() => _locked = false);
    _autoBackup();
  }

  /// Daily backup without any UI; failures are ignored and retried later.
  Future<void> _autoBackup() async {
    try {
      await ref.read(autoBackupProvider).runIfDue();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'حساب و کتاب',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      locale: const Locale('fa'),
      supportedLocales: const [Locale('fa')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: appRouter,
      builder: (context, child) => Stack(
        children: [
          // Keeps the current page (and its state) under the lock screen.
          Offstage(offstage: _locked, child: child),
          if (_locked)
            // LockPage lives outside the router's Navigator, so it needs
            // its own Overlay for text-field selection handles.
            Overlay(
              initialEntries: [
                OverlayEntry(
                  builder: (_) => LockPage(onUnlocked: _onUnlocked),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

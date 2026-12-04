import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/app_widgets.dart';
import 'data/providers.dart';
import 'data/sync/sync_status.dart';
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
      // Hand pending changes to Android WorkManager.
      if (!_locked) ref.read(autoSyncProvider).onPaused();
    } else if (state == AppLifecycleState.resumed) {
      final pausedAt = _pausedAt;
      _pausedAt = null;
      if (!_locked &&
          pausedAt != null &&
          DateTime.now().difference(pausedAt) >= relockAfter) {
        setState(() => _locked = true);
      } else if (!_locked) {
        ref.read(autoSyncProvider).onResumed();
      }
    }
  }

  void _onUnlocked() => setState(() => _locked = false);

  @override
  Widget build(BuildContext context) {
    // While unlocked the automatic sync runs; watching it here also
    // restarts it after the database is reopened (restore).
    if (!_locked) ref.watch(autoSyncProvider);
    final restoring =
        ref.watch(syncStatusProvider).phase == SyncPhase.restoring;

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
          // Nothing can be written while old data is being restored.
          if (restoring && !_locked) const _RestoringBarrier(),
        ],
      ),
    );
  }
}

/// Full-screen blocking message shown during a restore.
class _RestoringBarrier extends StatelessWidget {
  const _RestoringBarrier();

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: AbsorbPointer(
        child: ColoredBox(
          color: Colors.black.withValues(alpha: 0.55),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.xxl),
              child: Material(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.xl),
                child: const Padding(
                  padding: EdgeInsets.all(AppSpace.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppLogo(size: 56),
                      SizedBox(height: AppSpace.lg),
                      CircularProgressIndicator(),
                      SizedBox(height: AppSpace.lg),
                      Text(
                        'در حال بازگرداندن حساب‌ها از گوگل درایف…\n'
                        'لطفاً صبر کنید و اپلیکیشن را نبندید.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 15, height: 1.6),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

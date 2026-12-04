import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/drift.dart' show TableUpdateQuery;

import '../backup_controller.dart';
import '../database/app_database.dart';
import 'background_sync.dart';
import 'sync_status.dart';

/// Waits this long after the last change before uploading, so a burst of
/// changes (e.g. saving an entry and a phone number) becomes one backup.
const syncDebounce = Duration(seconds: 4);

/// Retry delays after failures: 30s, 1m, 2m, 5m, then every 15m.
Duration retryDelay(int failures) {
  const steps = [
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 2),
    Duration(minutes: 5),
  ];
  if (failures <= 0) return steps.first;
  return failures <= steps.length
      ? steps[failures - 1]
      : const Duration(minutes: 15);
}

/// Runs the automatic backup while the app is open:
/// - after every saved change (insert, edit, void, settings),
/// - when the internet comes back,
/// - when the app starts or returns to the foreground,
/// - with growing retry delays after failures.
///
/// When the app goes to the background with changes still queued, Android
/// WorkManager takes over ([scheduleBackgroundSync]).
class AutoSync {
  AutoSync({
    required this._controller,
    required this._db,
    required this._publish,
    required this._current,
    this._connectivity,
  });

  final BackupController _controller;
  final AppDatabase _db;
  final void Function(SyncStatus) _publish;
  final SyncStatus Function() _current;
  final Stream<List<ConnectivityResult>>? _connectivity;

  StreamSubscription<void>? _changes;
  StreamSubscription<List<ConnectivityResult>>? _network;
  Timer? _timer;
  int _failures = 0;
  bool _online = true;
  bool _disposed = false;

  void start() {
    _changes = _db
        .tableUpdates(
          TableUpdateQuery.onAllTables([
            _db.persons,
            _db.ledgerEntries,
            _db.cardEntries,
            _db.appSettings,
          ]),
        )
        .listen((_) => schedule(syncDebounce));
    try {
      _network = (_connectivity ?? Connectivity().onConnectivityChanged)
          .listen(_onNetwork);
    } catch (_) {
      // No connectivity plugin (tests/desktop): assume online.
    }
    schedule(const Duration(seconds: 2));
  }

  void _onNetwork(List<ConnectivityResult> results) {
    final online = results.any((r) => r != ConnectivityResult.none);
    final cameBack = online && !_online;
    _online = online;
    if (cameBack) {
      _failures = 0;
      schedule(const Duration(seconds: 1));
    } else if (!online) {
      unawaited(refresh(phase: SyncPhase.offline));
    }
  }

  /// Runs a sync after [delay] (replacing an earlier scheduled run).
  void schedule(Duration delay) {
    if (_disposed) return;
    _timer?.cancel();
    _timer = Timer(delay, () => unawaited(runNow()));
  }

  /// One sync attempt now.
  Future<void> runNow() async {
    if (_disposed) return;
    if (_current().phase == SyncPhase.restoring) return;
    if (!_online) {
      await refresh(phase: SyncPhase.offline);
      return;
    }
    if (await _db.pendingSyncCount() > 0) {
      await refresh(phase: SyncPhase.syncing);
    }
    final outcome = await _controller.syncPending();
    if (_disposed) return;
    switch (outcome) {
      case SyncOutcome.uploaded:
      case SyncOutcome.nothingToDo:
        _failures = 0;
        await cancelBackgroundSync();
        await refresh();
      case SyncOutcome.failed:
        _failures++;
        schedule(retryDelay(_failures));
        await scheduleBackgroundSync();
        await refresh(phase: SyncPhase.error);
      case SyncOutcome.needsRestore:
        await refresh(phase: SyncPhase.needsRestore);
      case SyncOutcome.notSignedIn:
      case SyncOutcome.busy:
        await refresh();
    }
  }

  /// App goes to the background: let Android finish pending work.
  Future<void> onPaused() async {
    if (await _db.pendingSyncCount() > 0) await scheduleBackgroundSync();
  }

  /// App comes back: sync anything left.
  void onResumed() => schedule(const Duration(seconds: 1));

  /// Publishes the current status (pending count, last backup, ...).
  Future<void> refresh({SyncPhase? phase}) async {
    if (_disposed) return;
    final email = await _controller.email();
    final pending = await _controller.pendingChanges();
    final last = await _controller.lastBackupAt();
    final error = await _controller.lastError();
    final resolved = phase ??
        (email == null
            ? SyncPhase.notConnected
            : pending > 0
                ? SyncPhase.pending
                : SyncPhase.upToDate);
    if (_disposed) return;
    _publish(
      SyncStatus(
        phase: resolved,
        pending: pending,
        lastSuccess: last,
        message: resolved == SyncPhase.error || resolved == SyncPhase.needsRestore
            ? error
            : null,
      ),
    );
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _changes?.cancel();
    _network?.cancel();
  }
}

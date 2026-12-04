import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the automatic Google Drive backup is doing right now.
enum SyncPhase {
  /// No Gmail connected: changes are queued but not uploaded.
  notConnected,

  /// Everything is backed up.
  upToDate,

  /// Changes are waiting to be uploaded.
  pending,

  /// Uploading now.
  syncing,

  /// No internet: changes wait in the queue.
  offline,

  /// The last attempt failed; it will be retried.
  error,

  /// Restoring data from Drive; writing is blocked until it finishes.
  restoring,

  /// Drive has data but this phone is empty: restore before backing up.
  needsRestore,
}

class SyncStatus {
  const SyncStatus({
    this.phase = SyncPhase.notConnected,
    this.pending = 0,
    this.lastSuccess,
    this.message,
  });

  final SyncPhase phase;

  /// Changes not yet in a backup.
  final int pending;
  final DateTime? lastSuccess;

  /// Last error, when [phase] is [SyncPhase.error].
  final String? message;

  SyncStatus copyWith({
    SyncPhase? phase,
    int? pending,
    DateTime? lastSuccess,
    String? message,
  }) =>
      SyncStatus(
        phase: phase ?? this.phase,
        pending: pending ?? this.pending,
        lastSuccess: lastSuccess ?? this.lastSuccess,
        message: message,
      );
}

/// Live sync status for the UI. It does not depend on the database, so it
/// survives the database being reopened after a restore.
class SyncStatusNotifier extends Notifier<SyncStatus> {
  @override
  SyncStatus build() => const SyncStatus();

  void set(SyncStatus status) => state = status;

  void setPhase(SyncPhase phase, {String? message}) =>
      state = state.copyWith(phase: phase, message: message);
}

final syncStatusProvider =
    NotifierProvider<SyncStatusNotifier, SyncStatus>(SyncStatusNotifier.new);

import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../backup_controller.dart';
import '../backup_service.dart';
import '../database/app_database.dart';
import '../settings_repository.dart';

/// Unique name of the one-off WorkManager job that uploads pending changes.
const backgroundSyncTask = 'drive-backup-sync';

/// Entry point Android calls in the background (WorkManager). It runs only
/// when Android decides to, with an internet connection, so the app never
/// has to stay alive in the background.
@pragma('vm:entry-point')
void backgroundSyncDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      return await runBackgroundSync();
    } catch (_) {
      return false; // WorkManager retries later with back-off.
    }
  });
}

/// Uploads queued changes once. Returns false only for errors worth a
/// retry (network/Drive); when there is no silent Google access in the
/// background it gives up and the app finishes the sync when opened.
Future<bool> runBackgroundSync() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = AppDatabase();
  try {
    final controller = BackupController(
      BackupService(),
      SettingsRepository(db),
      db,
    );
    final outcome = await controller.syncPending();
    return outcome != SyncOutcome.failed;
  } finally {
    await db.close();
  }
}

bool get _supported => Platform.isAndroid;

/// Registers WorkManager (call once in main).
Future<void> initBackgroundSync() async {
  if (!_supported) return;
  try {
    await Workmanager().initialize(backgroundSyncDispatcher);
  } catch (_) {}
}

/// Asks Android to upload the pending changes as soon as there is internet,
/// even if the app is closed. Replaces an earlier request (no duplicates).
Future<void> scheduleBackgroundSync() async {
  if (!_supported) return;
  try {
    await Workmanager().registerOneOffTask(
      backgroundSyncTask,
      backgroundSyncTask,
      initialDelay: const Duration(seconds: 15),
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingWorkPolicy.replace,
      backoffPolicy: BackoffPolicy.exponential,
      backoffPolicyDelay: const Duration(minutes: 1),
    );
  } catch (_) {}
}

/// Cancels the background request (everything is uploaded).
Future<void> cancelBackgroundSync() async {
  if (!_supported) return;
  try {
    await Workmanager().cancelByUniqueName(backgroundSyncTask);
  } catch (_) {}
}

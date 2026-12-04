import 'dart:io';

import '../database/app_database.dart';
import 'backup_files.dart';
import 'backup_remote.dart';

/// yyyy-MM-dd of a local day.
String dayKey(DateTime t) =>
    '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

/// Thrown when an upload would replace a backup that has data with an
/// empty database (fresh install not restored yet). Nothing is uploaded.
class EmptyOverwriteException implements Exception {
  @override
  String toString() =>
      'این موبایل هنوز حسابی ندارد ولی در گوگل درایف کاپی موجود است. '
      'اول حساب‌ها را بازگردانید.';
}

/// A backup copy downloaded and verified, ready to replace the live data.
class DownloadedBackup {
  const DownloadedBackup({
    required this.file,
    required this.source,
    this.accountId,
    this.accountEmail,
  });

  final File file;
  final RemoteBackup source;

  /// Google account the copy was downloaded from (set by the caller).
  final String? accountId;
  final String? accountEmail;

  DateTime? get modifiedTime => source.modified?.toLocal();

  DownloadedBackup forAccount(String? id, String? email) => DownloadedBackup(
        file: file,
        source: source,
        accountId: id,
        accountEmail: email,
      );
}

/// Uploads complete, consistent snapshots and finds the newest valid copy.
///
/// Every upload is a whole snapshot (the database is small), so any single
/// copy is enough for a full restore. Uploads happen only when there are
/// queued changes, so nothing is uploaded twice for the same state.
class BackupEngine {
  BackupEngine(this.tempDir);

  final Directory tempDir;

  /// Uploads a snapshot of [db] as a new version and prunes old versions.
  /// Returns the new version number.
  ///
  /// Throws [EmptyOverwriteException] instead of uploading an empty
  /// database over a backup that has data.
  Future<int> upload(AppDatabase db, BackupRemote remote, {DateTime? now}) async {
    final existing = await remote.list();
    final rows = await db.dataRowCount();
    if (wouldOverwriteWithEmpty(rows, existing)) {
      throw EmptyOverwriteException();
    }

    final generation = nextGeneration(existing);
    final today = dayKey(now ?? DateTime.now());
    final snapshot = File('${tempDir.path}/backup_upload_$generation.sqlite');
    await db.exportTo(snapshot);
    try {
      if (!await isValidBackupFile(snapshot)) {
        throw StateError('snapshot failed its own integrity check');
      }
      await remote.upload(
        snapshot,
        name: 'backup_g${generation.toString().padLeft(6, '0')}.sqlite',
        properties: {
          'gen': '$generation',
          'sha256': await fileSha256(snapshot),
          'rows': '$rows',
          'day': today,
          'schema': '${db.schemaVersion}',
        },
      );
    } finally {
      if (await snapshot.exists()) await snapshot.delete();
    }

    // Pruning is best effort: a failure here never fails the backup.
    try {
      final after = await remote.list();
      for (final old in versionsToPrune(after, today)) {
        await remote.delete(old.id);
      }
    } catch (_) {}
    return generation;
  }

  /// Downloads copies newest first and returns the first one that passes
  /// every check (checksum, SQLite integrity, app tables). Damaged copies
  /// are skipped. Returns null when there is no valid copy.
  Future<DownloadedBackup?> downloadNewestValid(BackupRemote remote) async {
    for (final candidate in restoreOrder(await remote.list())) {
      final file = File('${tempDir.path}/restore_${candidate.id}.sqlite');
      try {
        await remote.download(candidate.id, file);
        if (await isValidBackupFile(file, expectedSha256: candidate.sha256)) {
          return DownloadedBackup(file: file, source: candidate);
        }
      } catch (_) {
        // Try the next (older) copy.
      }
      if (await file.exists()) await file.delete();
    }
    return null;
  }

  /// True when the remote has at least one copy.
  Future<bool> hasAnyBackup(BackupRemote remote) async =>
      (await remote.list()).isNotEmpty;
}

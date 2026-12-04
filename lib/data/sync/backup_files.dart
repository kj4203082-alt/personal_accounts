import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:sqlite3/sqlite3.dart' as sql;

import '../database/db_file.dart';

/// Prepares a verified backup file to become the live database:
/// - the queued changes inside it are cleared (the copy *is* the backup),
/// - it is tied to the Google account it was restored from.
/// Only bookkeeping rows are touched; no financial data is changed.
void prepareRestoredFile(
  File file, {
  required String? ownerId,
  required String? ownerEmail,
}) {
  final db = sql.sqlite3.open(file.path);
  try {
    final hasQueue = db.select(
      "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'sync_queue'",
    ).isNotEmpty;
    if (hasQueue) db.execute('DELETE FROM sync_queue');
    void put(String key, String? value) {
      if (value == null) return;
      db.execute(
        'INSERT INTO app_settings ("key", "value") VALUES (?, ?) '
        'ON CONFLICT("key") DO UPDATE SET "value" = excluded."value"',
        [key, value],
      );
    }

    put('backup_owner_id', ownerId);
    put('backup_owner_email', ownerEmail);
    put('backup_email', ownerEmail);
  } finally {
    db.close();
  }
}

/// SHA-256 of a file as hex.
Future<String> fileSha256(File file) async =>
    sha256.convert(await file.readAsBytes()).toString();

/// Checks that a downloaded copy is a complete, healthy database of this
/// app before it may replace the live data:
/// 1. the checksum matches what was uploaded (when known),
/// 2. it is a SQLite file,
/// 3. `PRAGMA integrity_check` is ok,
/// 4. it has the app's main tables.
///
/// The file is opened read-only, so the check never changes it.
Future<bool> isValidBackupFile(File file, {String? expectedSha256}) async {
  if (!await isSqliteFile(file)) return false;
  if (expectedSha256 != null && await fileSha256(file) != expectedSha256) {
    return false;
  }
  sql.Database? db;
  try {
    db = sql.sqlite3.open(file.path, mode: sql.OpenMode.readOnly);
    final check = db.select('PRAGMA integrity_check');
    if (check.isEmpty || check.first.values.first != 'ok') return false;
    final tables = db.select(
      "SELECT COUNT(*) AS c FROM sqlite_master WHERE type = 'table' "
      "AND name IN ('persons', 'ledger_entries', 'app_settings')",
    );
    return tables.first['c'] == 3;
  } catch (_) {
    return false;
  } finally {
    db?.close();
  }
}

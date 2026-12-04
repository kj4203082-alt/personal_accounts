import 'dart:io';

/// One backup copy stored in the user's private Google Drive app folder.
class RemoteBackup {
  const RemoteBackup({
    required this.id,
    required this.name,
    this.generation,
    this.sha256,
    this.rows,
    this.day,
    this.modified,
  });

  final String id;
  final String name;

  /// Increasing version number; null for copies made by older app versions
  /// (backup_today / backup_yesterday).
  final int? generation;

  /// SHA-256 of the file, checked before restoring.
  final String? sha256;

  /// Rows of real data in the copy (people + entries + card entries).
  final int? rows;

  /// yyyy-MM-dd the copy was made.
  final String? day;
  final DateTime? modified;

  bool get isLegacy => generation == null;
}

/// Where backup copies live. The real one is the user's Google Drive app
/// folder (private to the user and this app); tests use an in-memory fake.
abstract class BackupRemote {
  Future<List<RemoteBackup>> list();

  Future<void> upload(
    File file, {
    required String name,
    required Map<String, String> properties,
  });

  Future<void> download(String id, File destination);

  Future<void> delete(String id);
}

/// Copies newest first: versioned copies by generation, then old-style
/// copies by modification time.
List<RemoteBackup> restoreOrder(List<RemoteBackup> all) {
  final list = all.toList()
    ..sort((a, b) {
      if (a.generation != null || b.generation != null) {
        return (b.generation ?? -1).compareTo(a.generation ?? -1);
      }
      final am = a.modified ?? DateTime(0);
      final bm = b.modified ?? DateTime(0);
      return bm.compareTo(am);
    });
  return list;
}

/// Next version number to upload.
int nextGeneration(List<RemoteBackup> all) {
  var max = 0;
  for (final b in all) {
    if ((b.generation ?? 0) > max) max = b.generation!;
  }
  return max + 1;
}

/// How many recent versions are always kept.
const keepGenerations = 5;

/// Old versions that may be removed after a successful upload.
///
/// Keeps the newest [keepGenerations] versions and, in addition, the newest
/// version from an earlier day than [today] (so a mistake made today never
/// destroys yesterday's state). Copies from older app versions are never
/// removed.
List<RemoteBackup> versionsToPrune(List<RemoteBackup> all, String today) {
  final versions = restoreOrder(all.where((b) => !b.isLegacy).toList());
  final keep = <String>{
    for (final b in versions.take(keepGenerations)) b.id,
  };
  final previousDay = versions
      .where((b) => b.day != null && b.day!.compareTo(today) < 0)
      .firstOrNull;
  if (previousDay != null) keep.add(previousDay.id);
  return [
    for (final b in versions)
      if (!keep.contains(b.id)) b,
  ];
}

/// True when uploading [localRows] rows would put an empty database on top
/// of a backup that has (or may have) data — e.g. right after a reinstall,
/// before the restore. Such an upload is never allowed.
bool wouldOverwriteWithEmpty(int localRows, List<RemoteBackup> remote) {
  if (localRows > 0) return false;
  return remote.any((b) => b.isLegacy || (b.rows ?? 0) > 0);
}

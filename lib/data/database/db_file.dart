import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Where drift_flutter keeps `driftDatabase(name: 'accounts')` by default.
Future<File> databaseFile() async {
  final dir = await getApplicationDocumentsDirectory();
  return File('${dir.path}/accounts.sqlite');
}

/// First 16 bytes of every SQLite database file.
const _sqliteHeader = 'SQLite format 3\u0000';

/// True when [bytes] start with the SQLite file header.
bool hasSqliteHeader(Uint8List bytes) {
  if (bytes.length < _sqliteHeader.length) return false;
  for (var i = 0; i < _sqliteHeader.length; i++) {
    if (bytes[i] != _sqliteHeader.codeUnitAt(i)) return false;
  }
  return true;
}

/// True when [file] exists and looks like a SQLite database.
Future<bool> isSqliteFile(File file) async {
  if (!await file.exists()) return false;
  final raf = await file.open();
  try {
    return hasSqliteHeader(await raf.read(_sqliteHeader.length));
  } finally {
    await raf.close();
  }
}

/// Replaces the live database file with [source]. The database must be
/// closed first. Leftover journal files of the old database are removed.
Future<void> replaceDatabaseFile(File source) async {
  final target = await databaseFile();
  for (final suffix in ['-journal', '-wal', '-shm']) {
    final f = File('${target.path}$suffix');
    if (await f.exists()) await f.delete();
  }
  await source.copy(target.path);
}

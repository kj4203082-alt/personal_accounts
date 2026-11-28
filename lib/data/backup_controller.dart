import 'backup_service.dart';
import 'database/app_database.dart';
import 'settings_repository.dart';

/// The automatic backup runs at most this often (when the app is opened or
/// comes back to the foreground).
const autoBackupInterval = Duration(hours: 3);

/// True when an automatic backup should run now.
bool isBackupDue(DateTime? lastBackupAt, DateTime now) =>
    lastBackupAt == null || now.difference(lastBackupAt) >= autoBackupInterval;

/// Runs backups and remembers the signed-in Gmail and the last backup time.
class BackupController {
  BackupController(this._service, this._settings, this._db);

  final BackupService _service;
  final SettingsRepository _settings;
  final AppDatabase _db;
  bool _running = false;

  static const _emailKey = 'backup_email';
  static const _lastAtKey = 'backup_last_at';

  /// Gmail used for backups, or null when backup is not set up.
  Future<String?> email() => _settings.getValue(_emailKey);

  /// Time of the last successful backup, or null.
  Future<DateTime?> lastBackupAt() async {
    final raw = await _settings.getValue(_lastAtKey);
    return raw == null ? null : DateTime.tryParse(raw);
  }

  /// Opens the Google account picker. Returns the Gmail, or null if the
  /// user cancelled. Takes a first backup right away.
  Future<String?> signIn() async {
    final account = await _service.signIn();
    if (account == null) return null;
    await _settings.setValue(_emailKey, account.email);
    await backupNow();
    return account.email;
  }

  Future<void> signOut() async {
    await _service.signOut();
    await _settings.deleteValue(_emailKey);
  }

  /// Backup started by the user (may show Google screens).
  Future<void> backupNow() => _run(interactive: true);

  /// Silent backup when one is due; does nothing if backup is not set up.
  Future<bool> runIfDue() async {
    if (_running || await email() == null) return false;
    if (!isBackupDue(await lastBackupAt(), DateTime.now())) return false;
    return _run(interactive: false);
  }

  Future<bool> _run({required bool interactive}) async {
    if (_running) return false;
    _running = true;
    try {
      final ok = await _service.backup(_db, interactive: interactive);
      if (ok) {
        await _settings.setValue(
          _lastAtKey,
          DateTime.now().toIso8601String(),
        );
      }
      return ok;
    } finally {
      _running = false;
    }
  }
}

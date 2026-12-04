import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path_provider/path_provider.dart';

import 'backup_service.dart';
import 'database/app_database.dart';
import 'settings_repository.dart';
import 'sync/backup_engine.dart';
import 'sync/backup_files.dart';
import 'sync/backup_remote.dart';

export 'sync/backup_engine.dart' show DownloadedBackup;

/// How a Google account relates to the data on this phone.
enum OwnerCheck {
  /// No Gmail owns this phone's data yet: this account becomes the owner.
  firstOwner,

  /// The account is the owner.
  sameOwner,

  /// Another Gmail owns this phone's data.
  otherAccount,
}

/// Decides whether [accountId]/[accountEmail] may back up this phone's data.
///
/// [ownerId] is the Google account id the data is tied to. Data from older
/// versions only remember [legacyEmail]; a matching email adopts the account.
OwnerCheck checkOwner({
  required String? ownerId,
  required String? legacyEmail,
  required String accountId,
  required String accountEmail,
}) {
  if (ownerId != null) {
    return ownerId == accountId ? OwnerCheck.sameOwner : OwnerCheck.otherAccount;
  }
  if (legacyEmail == null) return OwnerCheck.firstOwner;
  return legacyEmail.trim().toLowerCase() == accountEmail.trim().toLowerCase()
      ? OwnerCheck.sameOwner
      : OwnerCheck.otherAccount;
}

/// Thrown when a Gmail that does not own this phone's data tries to back
/// it up. [ownerEmail] is the Gmail the data belongs to.
class OwnerMismatchException extends BackupException {
  OwnerMismatchException(this.ownerEmail)
      : super(
          'حساب‌های این موبایل به جیمیل ${ownerEmail ?? 'دیگری'} وصل است. '
          'برای این‌که حساب‌ها مخلوط نشوند، با جیمیل دیگر کاپی گرفته نمی‌شود.',
        );

  final String? ownerEmail;
}

/// Result of connecting a Gmail.
enum SignInOutcome {
  /// The user closed the Google screen.
  canceled,

  /// Connected; the current data was backed up.
  backedUp,

  /// This phone was empty and the data was restored from Drive.
  restored,

  /// Both this phone and Drive have data: the user must choose
  /// ([BackupController.restoreFromDrive] or [BackupController.keepLocal]).
  needsDecision,
}

class SignInResult {
  const SignInResult(this.outcome, [this.email]);
  final SignInOutcome outcome;
  final String? email;
}

/// Result of one automatic sync attempt.
enum SyncOutcome {
  /// Nothing new since the last backup.
  nothingToDo,

  /// The pending changes are now in Drive.
  uploaded,

  /// No Gmail connected or no silent access (e.g. in the background).
  notSignedIn,

  /// This phone is empty but Drive has data: a restore is needed first.
  needsRestore,

  /// Network or Drive error; the changes stay queued and are retried.
  failed,

  /// Another sync is already running.
  busy,
}

/// Connects the user's Gmail, backs up automatically and restores.
///
/// Ownership: any Gmail can connect to a phone whose data has no owner yet;
/// from then on only that Gmail can back up this data. Moving the data to
/// another Gmail needs the app PIN, so a Gmail alone never gives access.
///
/// Safety: an empty phone never uploads over a backup that has data, and a
/// restore always uses the newest copy that passes every integrity check.
class BackupController {
  BackupController(
    this._service,
    this._settings,
    this._db, {
    this._replaceDatabase,
    this._onRestoring,
    Future<Directory> Function()? tempDirectory,
  }) : _tempDirectory = tempDirectory ?? getTemporaryDirectory;

  final BackupService _service;
  final SettingsRepository _settings;
  final AppDatabase _db;
  final Future<void> Function(File file)? _replaceDatabase;
  final void Function(bool restoring)? _onRestoring;
  final Future<Directory> Function() _tempDirectory;
  bool _running = false;

  /// Gmail currently connected for backups (cleared on sign-out).
  static const _emailKey = 'backup_email';
  static const _lastAtKey = 'backup_last_at';

  /// The Gmail that owns this data (kept after sign-out).
  static const _ownerIdKey = 'backup_owner_id';
  static const _ownerEmailKey = 'backup_owner_email';

  /// Last sync error (shown in Settings).
  static const _lastErrorKey = 'sync_last_error';

  /// Gmail used for backups, or null when not connected.
  Future<String?> email() => _settings.getValue(_emailKey);

  /// Gmail that owns this phone's data, or null when none yet.
  Future<String?> ownerEmail() async =>
      await _settings.getValue(_ownerEmailKey) ??
      await _settings.getValue(_emailKey);

  /// Time of the last successful backup, or null.
  Future<DateTime?> lastBackupAt() async {
    final raw = await _settings.getValue(_lastAtKey);
    return raw == null ? null : DateTime.tryParse(raw);
  }

  /// Last sync error, or null.
  Future<String?> lastError() => _settings.getValue(_lastErrorKey);

  /// Changes not yet in a backup.
  Future<int> pendingChanges() => _db.pendingSyncCount();

  Future<OwnerCheck> _check(String accountId, String accountEmail) async =>
      checkOwner(
        ownerId: await _settings.getValue(_ownerIdKey),
        legacyEmail: await _settings.getValue(_emailKey),
        accountId: accountId,
        accountEmail: accountEmail,
      );

  Future<BackupEngine> _engine() async => BackupEngine(await _tempDirectory());

  // ---------------------------------------------------------------- sign in

  /// Connects a Gmail (Google account picker), then:
  /// - Drive has no copy: backs up everything now (first full backup),
  /// - this phone is empty: restores the newest valid copy automatically,
  /// - both have data and this Gmail is new here: asks the user.
  ///
  /// Throws [OwnerMismatchException] (and signs the account out again) when
  /// another Gmail owns this data, unless [transfer] is true.
  Future<SignInResult> signIn({bool transfer = false}) async {
    final account = await _service.signIn();
    if (account == null) return const SignInResult(SignInOutcome.canceled);
    return connectAccount(
      id: account.id,
      email: account.email,
      transfer: transfer,
      remote: () async =>
          (await _service.remote(interactive: true, ownerId: account.id))!,
    );
  }

  /// What happens after the Google screen: ownership check, then the first
  /// full backup, an automatic restore, or a question to the user.
  @visibleForTesting
  Future<SignInResult> connectAccount({
    required String id,
    required String email,
    required Future<BackupRemote> Function() remote,
    bool transfer = false,
  }) async {
    final check = await _check(id, email);
    if (check == OwnerCheck.otherAccount && !transfer) {
      final owner = await ownerEmail();
      await _service.signOut();
      throw OwnerMismatchException(owner);
    }
    final newHere = check != OwnerCheck.sameOwner;

    await _settings.setValue(_ownerIdKey, id);
    await _settings.setValue(_ownerEmailKey, email);
    await _settings.setValue(_emailKey, email);

    final drive = await remote();
    final copies = await drive.list();
    final localRows = await _db.dataRowCount();

    if (copies.isNotEmpty && localRows == 0) {
      // Fresh install / empty phone: bring the old data back automatically.
      if (await _restoreNewest(drive, id, email)) {
        return SignInResult(SignInOutcome.restored, email);
      }
      throw BackupException('هیچ کاپی سالم در گوگل درایف پیدا نشد.');
    }
    if (copies.isNotEmpty && newHere) {
      return SignInResult(SignInOutcome.needsDecision, email);
    }
    // First connection: everything is backed up at once.
    await _upload(drive);
    return SignInResult(SignInOutcome.backedUp, email);
  }

  /// Ties this phone's data to another Gmail. Needs the app [pin].
  Future<SignInResult> transferTo(String pin) async {
    if (!await _settings.checkPin(pin)) {
      throw BackupException('رمز اپلیکیشن درست نیست.');
    }
    return signIn(transfer: true);
  }

  /// After [SignInOutcome.needsDecision]: keep this phone's data and back
  /// it up as the newest copy (older copies stay in Drive for a while).
  Future<void> keepLocal() async {
    final remote = await _ownerRemote(interactive: true);
    await _upload(remote!);
  }

  /// Signs out. The data stays tied to its Gmail, so connecting a
  /// different Gmail afterwards does not give access to it.
  Future<void> signOut() async {
    await _service.signOut();
    await _settings.deleteValue(_emailKey);
  }

  // ----------------------------------------------------------------- backup

  Future<BackupRemote?> _ownerRemote({required bool interactive}) async =>
      _service.remote(
        interactive: interactive,
        ownerId: await _settings.getValue(_ownerIdKey),
      );

  Future<void> _upload(BackupRemote remote) async {
    final upTo = await _db.lastSyncQueueId();
    await (await _engine()).upload(_db, remote);
    await _db.clearSyncQueueUpTo(upTo);
    await _settings.setValue(_lastAtKey, DateTime.now().toIso8601String());
    await _settings.deleteValue(_lastErrorKey);
  }

  /// Backup started by the user (may show Google screens). Uploads even
  /// when nothing changed.
  Future<void> backupNow() async {
    if (_running) return;
    _running = true;
    try {
      final remote = await _ownerRemote(interactive: true);
      try {
        await _upload(remote!);
      } on EmptyOverwriteException catch (e) {
        throw BackupException(e.toString());
      }
    } finally {
      _running = false;
    }
  }

  /// Automatic sync: uploads one snapshot when changes are queued (or no
  /// backup exists yet). Never shows UI. Safe to call often: it does
  /// nothing when there is nothing new, so no duplicate backups are made.
  Future<SyncOutcome> syncPending() async {
    if (_running) return SyncOutcome.busy;
    if (await email() == null) return SyncOutcome.notSignedIn;
    final pending = await _db.pendingSyncCount();
    if (pending == 0 && await lastBackupAt() != null) {
      return SyncOutcome.nothingToDo;
    }
    _running = true;
    try {
      final remote = await _ownerRemote(interactive: false);
      if (remote == null) return SyncOutcome.notSignedIn;
      await _upload(remote);
      return SyncOutcome.uploaded;
    } on EmptyOverwriteException catch (e) {
      await _settings.setValue(_lastErrorKey, e.toString());
      return SyncOutcome.needsRestore;
    } catch (e) {
      await _settings.setValue(_lastErrorKey, '$e');
      return SyncOutcome.failed;
    } finally {
      _running = false;
    }
  }

  // ---------------------------------------------------------------- restore

  /// Downloads the newest copy that passes every check (Settings → restore).
  /// Returns null when Drive has no valid copy.
  Future<DownloadedBackup?> downloadNewest() async {
    final remote = await _service.remote(interactive: true);
    final copy = await (await _engine()).downloadNewestValid(remote!);
    final user = _service.currentUser;
    return copy?.forAccount(user?.id, user?.email);
  }

  /// True when [backup] comes from a Gmail other than this data's owner.
  Future<bool> isForeign(DownloadedBackup backup) async {
    if (backup.accountId == null) return false;
    return await _check(backup.accountId!, backup.accountEmail ?? '') ==
        OwnerCheck.otherAccount;
  }

  /// After [SignInOutcome.needsDecision]: replace this phone's data with
  /// the newest copy from Drive.
  Future<bool> restoreFromDrive() async {
    final remote = await _ownerRemote(interactive: true);
    final user = _service.currentUser;
    return _restoreNewest(remote!, user?.id, user?.email);
  }

  Future<bool> _restoreNewest(
    BackupRemote remote,
    String? accountId,
    String? accountEmail,
  ) async {
    final copy = await (await _engine()).downloadNewestValid(remote);
    if (copy == null) return false;
    await applyRestore(copy.forAccount(accountId, accountEmail));
    return true;
  }

  /// Replaces the live database with a verified copy. While this runs the
  /// app shows a blocking screen, so nothing new is written on top of the
  /// data being restored.
  Future<void> applyRestore(DownloadedBackup copy) async {
    final replace = _replaceDatabase;
    if (replace == null) {
      throw StateError('restore is not available here');
    }
    _onRestoring?.call(true);
    try {
      prepareRestoredFile(
        copy.file,
        ownerId: copy.accountId,
        ownerEmail: copy.accountEmail,
      );
      await replace(copy.file);
    } finally {
      if (await copy.file.exists()) await copy.file.delete();
      _onRestoring?.call(false);
    }
  }
}

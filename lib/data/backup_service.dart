import 'dart:io';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../core/google_config.dart';
import 'database/app_database.dart';
import 'database/db_file.dart';

/// A backup failure with a message the user can read (Dari).
class BackupException implements Exception {
  BackupException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Turns a google_sign_in error into a readable Dari message.
String describeSignInError(GoogleSignInException e) {
  switch (e.code) {
    case GoogleSignInExceptionCode.clientConfigurationError:
    case GoogleSignInExceptionCode.providerConfigurationError:
      return 'تنظیمات گوگل درست نیست (Client ID یا SHA-1). '
          'جزئیات: ${e.description ?? e.code.name}';
    case GoogleSignInExceptionCode.uiUnavailable:
      return 'صفحهٔ ورود گوگل باز نشد. انترنت و Google Play Services را بررسی کنید.';
    case GoogleSignInExceptionCode.interrupted:
      return 'ورود قطع شد. دوباره کوشش کنید.';
    case GoogleSignInExceptionCode.userMismatch:
      return 'حساب گوگل دیگری انتخاب شد.';
    case GoogleSignInExceptionCode.canceled:
      return 'ورود لغو شد.';
    case GoogleSignInExceptionCode.unknownError:
      return 'خطای ورود: ${e.description ?? e.code.name}';
  }
}

/// Local calendar day as yyyy-MM-dd; used to know whether today's remote
/// copy is really from today.
String dayKey(DateTime t) =>
    '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

/// What to do with the remote copies before uploading a new one.
enum RotationAction {
  /// No copy yet: just create today's.
  createToday,

  /// Today's copy is from today: overwrite it, keep yesterday's as is.
  replaceToday,

  /// Today's copy is from an earlier day: it becomes yesterday's
  /// (the old yesterday's copy is removed), then a new today's is created.
  rotate,
}

/// Decides the rotation from the day stored on the remote "today" copy.
RotationAction decideRotation({required String? remoteTodayDay, required String today}) {
  if (remoteTodayDay == null) return RotationAction.createToday;
  if (remoteTodayDay == today) return RotationAction.replaceToday;
  return RotationAction.rotate;
}

/// An http client that adds the Google authorization header to every
/// request, so googleapis (Drive API) calls are authenticated.
class _GoogleAuthClient extends http.BaseClient {
  _GoogleAuthClient(this._headers);

  final Map<String, String> _headers;
  final _inner = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(_headers);
    return _inner.send(request);
  }
}

/// Backs up the database to the private appData folder of the user's
/// Google Drive. As in the proposal there are only two copies: today's and
/// yesterday's, so a mistake today never destroys yesterday's copy.
class BackupService {
  BackupService() : _googleSignIn = GoogleSignIn.instance;

  final GoogleSignIn _googleSignIn;
  bool _initialized = false;
  GoogleSignInAccount? _currentUser;

  static const _scopes = [drive.DriveApi.driveAppdataScope];
  static const _todayName = 'backup_today.sqlite';
  static const _yesterdayName = 'backup_yesterday.sqlite';
  static const _dayProperty = 'day';

  /// The signed-in Google account, or null.
  GoogleSignInAccount? get currentUser => _currentUser;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    if (googleServerClientId.isEmpty) {
      throw BackupException(
        'Client ID گوگل تنظیم نشده است (lib/core/google_config.dart).',
      );
    }
    await _googleSignIn.initialize(serverClientId: googleServerClientId);
    _initialized = true;
  }

  /// Opens the Google account picker and asks for Drive access. Returns null
  /// only when the user cancels; other failures throw [BackupException].
  Future<GoogleSignInAccount?> signIn() async {
    await _ensureInitialized();
    try {
      final account = await _googleSignIn.authenticate(scopeHint: _scopes);
      await account.authorizationClient.authorizeScopes(_scopes);
      _currentUser = account;
      return account;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      throw BackupException(describeSignInError(e));
    }
  }

  Future<void> signOut() async {
    await _ensureInitialized();
    await _googleSignIn.signOut();
    _currentUser = null;
  }

  /// Drive client. With [interactive] false nothing is shown to the user
  /// and null is returned when access is not already granted.
  Future<drive.DriveApi?> _driveApi({required bool interactive}) async {
    await _ensureInitialized();
    try {
      var account = _currentUser;
      account ??= await _googleSignIn.attemptLightweightAuthentication();
      if (account == null) {
        if (!interactive) return null;
        account = await _googleSignIn.authenticate(scopeHint: _scopes);
      }
      _currentUser = account;

      final client = account.authorizationClient;
      var authorization = await client.authorizationForScopes(_scopes);
      if (authorization == null) {
        if (!interactive) return null;
        authorization = await client.authorizeScopes(_scopes);
      }
      return drive.DriveApi(
        _GoogleAuthClient({
          'Authorization': 'Bearer ${authorization.accessToken}',
        }),
      );
    } on GoogleSignInException catch (e) {
      if (!interactive) return null;
      throw BackupException(describeSignInError(e));
    }
  }

  Future<drive.File?> _findFile(drive.DriveApi api, String name) async {
    final result = await api.files.list(
      spaces: 'appDataFolder',
      q: "name = '$name' and trashed = false",
      $fields: 'files(id, name, appProperties, modifiedTime)',
    );
    final files = result.files;
    if (files == null || files.isEmpty) return null;
    return files.first;
  }

  Future<void> _downloadTo(
    drive.DriveApi api,
    String fileId,
    File destination,
  ) async {
    final media = await api.files.get(
      fileId,
      downloadOptions: drive.DownloadOptions.fullMedia,
    ) as drive.Media;
    final sink = destination.openWrite();
    await media.stream.pipe(sink);
  }

  /// Uploads a snapshot of [db] as today's copy, rotating today's old copy
  /// into yesterday's when it is from an earlier day.
  ///
  /// With [interactive] false (automatic daily backup) nothing is shown and
  /// false is returned when the user is not signed in. Returns true on
  /// success.
  Future<bool> backup(AppDatabase db, {bool interactive = true}) async {
    final api = await _driveApi(interactive: interactive);
    if (api == null) return false;

    final tempDir = await getTemporaryDirectory();
    final snapshot = File('${tempDir.path}/backup_snapshot.sqlite');
    await db.exportTo(snapshot);
    try {
      final today = dayKey(DateTime.now());
      final remoteToday = await _findFile(api, _todayName);
      final action = decideRotation(
        remoteTodayDay: remoteToday?.appProperties?[_dayProperty],
        today: today,
      );

      if (action == RotationAction.rotate) {
        final oldYesterday = await _findFile(api, _yesterdayName);
        if (oldYesterday != null) await api.files.delete(oldYesterday.id!);
        await api.files.update(drive.File(name: _yesterdayName), remoteToday!.id!);
      }

      final media = drive.Media(snapshot.openRead(), await snapshot.length());
      final meta = drive.File(appProperties: {_dayProperty: today});
      if (action == RotationAction.replaceToday) {
        await api.files.update(meta, remoteToday!.id!, uploadMedia: media);
      } else {
        meta
          ..name = _todayName
          ..parents = ['appDataFolder'];
        await api.files.create(meta, uploadMedia: media);
      }
      return true;
    } finally {
      if (await snapshot.exists()) await snapshot.delete();
    }
  }

  /// Downloads the newest remote copy (today's, else yesterday's) into a
  /// temporary file and checks that it is a database. The live database is
  /// not touched. Returns null when Drive has no copy.
  Future<DownloadedBackup?> download() async {
    final api = await _driveApi(interactive: true);
    final tempDir = await getTemporaryDirectory();
    for (final name in [_todayName, _yesterdayName]) {
      final remote = await _findFile(api!, name);
      if (remote == null) continue;
      final file = File('${tempDir.path}/restore_$name');
      await _downloadTo(api, remote.id!, file);
      if (!await isSqliteFile(file)) {
        await file.delete();
        throw BackupException('فایل کاپی در گوگل درایف خراب است.');
      }
      return DownloadedBackup(
        file: file,
        isToday: name == _todayName,
        modifiedTime: remote.modifiedTime?.toLocal(),
      );
    }
    return null;
  }
}

/// A backup downloaded from Drive, ready to replace the live database.
class DownloadedBackup {
  const DownloadedBackup({
    required this.file,
    required this.isToday,
    this.modifiedTime,
  });
  final File file;
  final bool isToday;
  final DateTime? modifiedTime;
}

import 'dart:io';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

import '../core/google_config.dart';
import 'sync/backup_remote.dart';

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

/// Google sign-in and access to the user's private Drive app folder.
///
/// Backups live in `appDataFolder`: only this app, signed in as this user,
/// can see them, so each user's data stays in their own Drive.
class BackupService {
  BackupService() : _googleSignIn = GoogleSignIn.instance;

  final GoogleSignIn _googleSignIn;
  bool _initialized = false;
  GoogleSignInAccount? _currentUser;

  static const _scopes = [drive.DriveApi.driveAppdataScope];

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

  /// The signed-in user's Drive app folder.
  ///
  /// With [interactive] false nothing is shown to the user, and null is
  /// returned when access is not already granted (e.g. in the background).
  /// When [ownerId] is given, null (silent) or an error (interactive) is
  /// returned if another Google account is signed in, so one user's data
  /// never goes to another user's Drive.
  Future<BackupRemote?> remote({
    required bool interactive,
    String? ownerId,
  }) async {
    await _ensureInitialized();
    try {
      var account = _currentUser;
      account ??= await _googleSignIn.attemptLightweightAuthentication();
      if (account == null) {
        if (!interactive) return null;
        account = await _googleSignIn.authenticate(scopeHint: _scopes);
      }
      _currentUser = account;

      if (ownerId != null && account.id != ownerId) {
        if (!interactive) return null;
        throw BackupException(
          'جیمیلی که وارد شده، صاحب حساب‌های این موبایل نیست.',
        );
      }

      final client = account.authorizationClient;
      var authorization = await client.authorizationForScopes(_scopes);
      if (authorization == null) {
        if (!interactive) return null;
        authorization = await client.authorizeScopes(_scopes);
      }
      return DriveBackupRemote(
        drive.DriveApi(
          _GoogleAuthClient({
            'Authorization': 'Bearer ${authorization.accessToken}',
          }),
        ),
      );
    } on GoogleSignInException catch (e) {
      if (!interactive) return null;
      throw BackupException(describeSignInError(e));
    }
  }
}

/// [BackupRemote] backed by the Drive `appDataFolder`.
class DriveBackupRemote implements BackupRemote {
  DriveBackupRemote(this._api);

  final drive.DriveApi _api;

  @override
  Future<List<RemoteBackup>> list() async {
    final result = await _api.files.list(
      spaces: 'appDataFolder',
      q: "trashed = false and name contains 'backup_'",
      $fields: 'files(id, name, appProperties, modifiedTime)',
      pageSize: 100,
    );
    return [
      for (final f in result.files ?? const <drive.File>[])
        if (f.id != null && f.name != null && f.name!.endsWith('.sqlite'))
          RemoteBackup(
            id: f.id!,
            name: f.name!,
            generation: int.tryParse(f.appProperties?['gen'] ?? ''),
            sha256: f.appProperties?['sha256'],
            rows: int.tryParse(f.appProperties?['rows'] ?? ''),
            day: f.appProperties?['day'],
            modified: f.modifiedTime,
          ),
    ];
  }

  @override
  Future<void> upload(
    File file, {
    required String name,
    required Map<String, String> properties,
  }) async {
    await _api.files.create(
      drive.File(
        name: name,
        parents: ['appDataFolder'],
        appProperties: properties,
      ),
      uploadMedia: drive.Media(file.openRead(), await file.length()),
    );
  }

  @override
  Future<void> download(String id, File destination) async {
    final media = await _api.files.get(
      id,
      downloadOptions: drive.DownloadOptions.fullMedia,
    ) as drive.Media;
    final sink = destination.openWrite();
    await media.stream.pipe(sink);
  }

  @override
  Future<void> delete(String id) => _api.files.delete(id);
}

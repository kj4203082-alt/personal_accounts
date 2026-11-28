import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:convert' show utf8;

import 'database/app_database.dart';

/// Hashes a PIN with SHA-256 so the raw password is never stored.
String hashPin(String pin) => sha256.convert(utf8.encode(pin)).toString();

class SettingsRepository {
  SettingsRepository(this.db, {FlutterSecureStorage? secureStorage})
      : _secure = secureStorage ?? const FlutterSecureStorage();

  final AppDatabase db;
  final FlutterSecureStorage _secure;

  static const _pinHashKey = 'app_pin_hash';

  /// True once a PIN has been set.
  Future<bool> hasPin() async => (await _secure.read(key: _pinHashKey)) != null;

  /// Sets or replaces the PIN.
  Future<void> setPin(String pin) =>
      _secure.write(key: _pinHashKey, value: hashPin(pin));

  /// Checks a typed PIN against the stored hash.
  Future<bool> checkPin(String pin) async {
    final stored = await _secure.read(key: _pinHashKey);
    if (stored == null) return false;
    return stored == hashPin(pin);
  }

  /// Removes the PIN (used only for a full reset).
  Future<void> clearPin() => _secure.delete(key: _pinHashKey);

  /// Reads one setting value (name, phone, logo path, ...). Null if unset.
  Future<String?> getValue(String key) async {
    final row = await (db.select(db.appSettings)
          ..where((s) => s.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  /// Removes one setting value.
  Future<void> deleteValue(String key) async {
    await (db.delete(db.appSettings)..where((s) => s.key.equals(key))).go();
  }

  /// Saves or replaces one setting value.
  Future<void> setValue(String key, String value) async {
    await db.into(db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: key, value: value),
        );
  }
}
import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:convert' show utf8;

import 'database/app_database.dart';


String hashPin(String pin) => sha256.convert(utf8.encode(pin)).toString();

class SettingsRepository {
  SettingsRepository(this.db, {FlutterSecureStorage? secureStorage})
      : _secure = secureStorage ?? const FlutterSecureStorage();

  final AppDatabase db;
  final FlutterSecureStorage _secure;

  static const _pinHashKey = 'app_pin_hash';


  Future<bool> hasPin() async => (await _secure.read(key: _pinHashKey)) != null;

  
  Future<void> setPin(String pin) =>
      _secure.write(key: _pinHashKey, value: hashPin(pin));

  
  Future<bool> checkPin(String pin) async {
    final stored = await _secure.read(key: _pinHashKey);
    if (stored == null) return false;
    return stored == hashPin(pin);
  }

 
  Future<void> clearPin() => _secure.delete(key: _pinHashKey);

 
  Future<String?> getValue(String key) async {
    final row = await (db.select(db.appSettings)
          ..where((s) => s.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

 
  Future<void> deleteValue(String key) async {
    await (db.delete(db.appSettings)..where((s) => s.key.equals(key))).go();
  }

 
  Future<void> setValue(String key, String value) async {
    await db.into(db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: key, value: value),
        );
  }
}
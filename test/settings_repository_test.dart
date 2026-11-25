import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/data/database/app_database.dart';
import 'package:personal_accounts/data/settings_repository.dart';

/// A fake secure storage that keeps values in memory, for tests.
class _FakeSecureStorage extends FlutterSecureStoragePlatform {
  final _store = <String, String>{};

  @override
  Future<void> write({
    required String key,
    required String? value,
    required Map<String, String> options,
  }) async {
    if (value == null) {
      _store.remove(key);
    } else {
      _store[key] = value;
    }
  }

  @override
  Future<String?> read({
    required String key,
    required Map<String, String> options,
  }) async =>
      _store[key];

  @override
  Future<void> delete({
    required String key,
    required Map<String, String> options,
  }) async =>
      _store.remove(key);

  @override
  Future<void> deleteAll({required Map<String, String> options}) async =>
      _store.clear();

  @override
  Future<Map<String, String>> readAll({
    required Map<String, String> options,
  }) async =>
      Map.of(_store);

  @override
  Future<bool> containsKey({
    required String key,
    required Map<String, String> options,
  }) async =>
      _store.containsKey(key);
}

void main() {
  late AppDatabase db;
  late SettingsRepository repo;

  setUp(() {
    FlutterSecureStoragePlatform.instance = _FakeSecureStorage();
    db = AppDatabase(NativeDatabase.memory());
    repo = SettingsRepository(db, secureStorage: const FlutterSecureStorage());
  });

  tearDown(() async => db.close());

  test('hashPin never returns the plain pin', () {
    expect(hashPin('1234'), isNot('1234'));
    expect(hashPin('1234').length, 64);
  });

  test('same pin gives the same hash', () {
    expect(hashPin('1234'), hashPin('1234'));
  });

  test('different pins give different hashes', () {
    expect(hashPin('1234'), isNot(hashPin('4321')));
  });

  test('no pin set at first', () async {
    expect(await repo.hasPin(), isFalse);
  });

  test('set and check a correct pin', () async {
    await repo.setPin('1234');
    expect(await repo.hasPin(), isTrue);
    expect(await repo.checkPin('1234'), isTrue);
  });

  test('wrong pin is rejected', () async {
    await repo.setPin('1234');
    expect(await repo.checkPin('0000'), isFalse);
  });

  test('changing the pin replaces the old one', () async {
    await repo.setPin('1234');
    await repo.setPin('5678');
    expect(await repo.checkPin('1234'), isFalse);
    expect(await repo.checkPin('5678'), isTrue);
  });

  test('clearing the pin removes it', () async {
    await repo.setPin('1234');
    await repo.clearPin();
    expect(await repo.hasPin(), isFalse);
  });

  test('settings values round-trip', () async {
    expect(await repo.getValue('hawala_name'), isNull);
    await repo.setValue('hawala_name', 'Etihad Amu');
    expect(await repo.getValue('hawala_name'), 'Etihad Amu');
    await repo.setValue('hawala_name', 'New Name');
    expect(await repo.getValue('hawala_name'), 'New Name');
  });
}
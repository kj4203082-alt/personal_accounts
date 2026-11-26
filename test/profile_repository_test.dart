import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/data/database/app_database.dart';
import 'package:personal_accounts/data/models/enums.dart';
import 'package:personal_accounts/data/profile_repository.dart';
import 'package:personal_accounts/data/settings_repository.dart';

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
  late ProfileRepository repo;

  setUp(() {
    FlutterSecureStoragePlatform.instance = _FakeSecureStorage();
    db = AppDatabase(NativeDatabase.memory());
    final settings =
        SettingsRepository(db, secureStorage: const FlutterSecureStorage());
    repo = ProfileRepository(settings);
  });

  tearDown(() async => db.close());

  test('empty profile at first', () async {
    final p = await repo.getProfile(Section.hawala);
    expect(p.isEmpty, isTrue);
  });

  test('hawala and khoraka profiles are separate', () async {
    await repo.setName(Section.hawala, 'Etihad Amu');
    await repo.setName(Section.khoraka, 'My Shop');

    expect((await repo.getProfile(Section.hawala)).name, 'Etihad Amu');
    expect((await repo.getProfile(Section.khoraka)).name, 'My Shop');
  });

  test('phone can be set independently of name', () async {
    await repo.setPhone(Section.hawala, '0744123456');
    final p = await repo.getProfile(Section.hawala);
    expect(p.phone, '0744123456');
    expect(p.name, isNull);
  });

  test('updating a value replaces the old one', () async {
    await repo.setName(Section.hawala, 'Old Name');
    await repo.setName(Section.hawala, 'New Name');
    expect((await repo.getProfile(Section.hawala)).name, 'New Name');
  });
}
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/data/backup_controller.dart';
import 'package:personal_accounts/data/backup_service.dart';
import 'package:personal_accounts/data/database/app_database.dart';
import 'package:personal_accounts/data/settings_repository.dart';
import 'package:personal_accounts/data/sync/backup_remote.dart';

/// Any Gmail may sign in, but this phone's data is tied to the first one,
/// so another Gmail can never back it up or silently replace it.
void main() {
  group('checkOwner', () {
    test('first Gmail on a phone becomes the owner', () {
      expect(
        checkOwner(
          ownerId: null,
          legacyEmail: null,
          accountId: '111',
          accountEmail: 'a@gmail.com',
        ),
        OwnerCheck.firstOwner,
      );
    });

    test('the owner signs in again', () {
      expect(
        checkOwner(
          ownerId: '111',
          legacyEmail: null,
          accountId: '111',
          accountEmail: 'a@gmail.com',
        ),
        OwnerCheck.sameOwner,
      );
    });

    test('another Gmail is refused', () {
      expect(
        checkOwner(
          ownerId: '111',
          legacyEmail: 'a@gmail.com',
          accountId: '222',
          accountEmail: 'b@gmail.com',
        ),
        OwnerCheck.otherAccount,
      );
    });

    test('older data (email only) adopts the same Gmail, any letter case', () {
      expect(
        checkOwner(
          ownerId: null,
          legacyEmail: 'A@Gmail.com',
          accountId: '111',
          accountEmail: 'a@gmail.com',
        ),
        OwnerCheck.sameOwner,
      );
    });

    test('older data (email only) refuses a different Gmail', () {
      expect(
        checkOwner(
          ownerId: null,
          legacyEmail: 'a@gmail.com',
          accountId: '222',
          accountEmail: 'b@gmail.com',
        ),
        OwnerCheck.otherAccount,
      );
    });
  });

  group('restore from another Gmail', () {
    late AppDatabase db;
    late SettingsRepository settings;
    late BackupController controller;
    final file = File('unused.sqlite');

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      settings = SettingsRepository(db);
      controller = BackupController(BackupService(), settings, db);
    });
    tearDown(() => db.close());

    DownloadedBackup from(String id, String email) => DownloadedBackup(
          file: file,
          source: const RemoteBackup(id: 'x', name: 'backup_g000001.sqlite'),
          accountId: id,
          accountEmail: email,
        );

    test('a phone without an owner accepts any backup (new phone)', () async {
      expect(await controller.isForeign(from('222', 'b@gmail.com')), isFalse);
    });

    test("the owner's own backup is not foreign", () async {
      await settings.setValue('backup_owner_id', '111');
      expect(await controller.isForeign(from('111', 'a@gmail.com')), isFalse);
    });

    test("another Gmail's backup is foreign (needs the PIN)", () async {
      await settings.setValue('backup_owner_id', '111');
      await settings.setValue('backup_owner_email', 'a@gmail.com');
      expect(await controller.isForeign(from('222', 'b@gmail.com')), isTrue);
      expect(await controller.ownerEmail(), 'a@gmail.com');
    });

    test('signing out keeps the owner, so the data stays protected', () async {
      await settings.setValue('backup_owner_id', '111');
      await settings.setValue('backup_owner_email', 'a@gmail.com');
      await settings.setValue('backup_email', 'a@gmail.com');
      await settings.deleteValue('backup_email'); // what signOut() clears
      expect(await controller.email(), isNull);
      expect(await controller.ownerEmail(), 'a@gmail.com');
      expect(await controller.isForeign(from('222', 'b@gmail.com')), isTrue);
    });
  });
}

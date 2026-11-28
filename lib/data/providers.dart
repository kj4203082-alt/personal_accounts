import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'backup_controller.dart';
import 'backup_service.dart';
import 'database/app_database.dart';
import 'ledger_repository.dart';
import 'models/enums.dart';
import 'profile_repository.dart';
import 'settings_repository.dart';

/// The open database. Invalidating it (after a restore) reopens the file
/// and rebuilds everything that depends on it.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});
final ledgerRepositoryProvider = Provider<LedgerRepository>(
  (ref) => LedgerRepository(ref.watch(databaseProvider)),
);
final personSummariesProvider =
    StreamProvider.family<List<PersonSummary>, Section>((ref, section) {
  return ref.watch(ledgerRepositoryProvider).watchPersonSummaries(section);
});
final personEntriesProvider =
    StreamProvider.family<List<LedgerEntry>, int>((ref, personId) {
  return ref.watch(ledgerRepositoryProvider).watchEntriesOf(personId);
});

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(databaseProvider)),
);

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(ref.watch(settingsRepositoryProvider)),
);

/// Google sign-in and Drive access. Does not depend on the database, so the
/// sign-in survives a restore.
final backupServiceProvider = Provider<BackupService>((ref) => BackupService());

final autoBackupProvider = Provider<BackupController>(
  (ref) => BackupController(
    ref.watch(backupServiceProvider),
    ref.watch(settingsRepositoryProvider),
    ref.watch(databaseProvider),
  ),
);

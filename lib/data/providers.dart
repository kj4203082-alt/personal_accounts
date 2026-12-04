import 'card_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'backup_controller.dart';
import 'backup_service.dart';
import 'database/app_database.dart';
import 'ledger_repository.dart';
import 'models/enums.dart';
import 'profile_repository.dart';
import 'settings_repository.dart';
import 'database/db_file.dart';
import 'sync/auto_sync.dart';
import 'sync/sync_status.dart';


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

/// Backup, automatic sync and restore for the current database.
final autoBackupProvider = Provider<BackupController>(
  (ref) => BackupController(
    ref.watch(backupServiceProvider),
    ref.watch(settingsRepositoryProvider),
    ref.watch(databaseProvider),
    // Restore: close the live database, swap the file, reopen everything.
    replaceDatabase: (file) async {
      await ref.read(databaseProvider).close();
      await replaceDatabaseFile(file);
      ref.invalidate(databaseProvider);
    },
    onRestoring: (restoring) => ref
        .read(syncStatusProvider.notifier)
        .setPhase(restoring ? SyncPhase.restoring : SyncPhase.upToDate),
  ),
);

/// The automatic Google Drive sync. Started after unlocking; recreated
/// (and restarted) automatically when the database is reopened.
final autoSyncProvider = Provider<AutoSync>((ref) {
  final status = ref.read(syncStatusProvider.notifier);
  final sync = AutoSync(
    controller: ref.watch(autoBackupProvider),
    db: ref.watch(databaseProvider),
    publish: status.set,
    current: () => ref.read(syncStatusProvider),
  )..start();
  ref.onDispose(sync.dispose);
  return sync;
});

final cardRepositoryProvider = Provider<CardRepository>(
  (ref) => CardRepository(ref.watch(databaseProvider)),
);

final cardEntriesProvider = StreamProvider.family<List<CardEntryRow>, int>(
  (ref, groupId) => ref.watch(cardRepositoryProvider).watchAll(groupId),
);

final cardTotalProvider = StreamProvider<int>(
  (ref) => ref.watch(cardRepositoryProvider).watchCombinedTotal(),
);
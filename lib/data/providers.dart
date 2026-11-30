import 'card_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'backup_controller.dart';
import 'backup_service.dart';
import 'database/app_database.dart';
import 'ledger_repository.dart';
import 'models/enums.dart';
import 'profile_repository.dart';
import 'settings_repository.dart';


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


final backupServiceProvider = Provider<BackupService>((ref) => BackupService());

final autoBackupProvider = Provider<BackupController>(
  (ref) => BackupController(
    ref.watch(backupServiceProvider),
    ref.watch(settingsRepositoryProvider),
    ref.watch(databaseProvider),
  ),
);

final cardRepositoryProvider = Provider<CardRepository>(
  (ref) => CardRepository(ref.watch(databaseProvider)),
);

final cardEntriesProvider = StreamProvider.family<List<CardEntryRow>, int>(
  (ref, groupId) => ref.watch(cardRepositoryProvider).watchAll(groupId),
);final cardTotalProvider = StreamProvider<int>(
  (ref) => ref.watch(cardRepositoryProvider).watchCombinedTotal(),
);
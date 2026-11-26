import 'profile_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'database/app_database.dart';
import 'ledger_repository.dart';
import 'models/enums.dart';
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
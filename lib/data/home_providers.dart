import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'journal_repository.dart';
import 'models/enums.dart';
import 'models/totals.dart';
import 'providers.dart';
final journalRepositoryProvider = Provider<JournalRepository>(
  (ref) => JournalRepository(ref.watch(databaseProvider)),
);
/// Totals of one section (owed to you and owed by you, per currency).
final sectionTotalsProvider =
    StreamProvider.family<SectionTotals, Section>((ref, section) {
  return ref
      .watch(ledgerRepositoryProvider)
      .watchPersonSummaries(section)
      .map((list) => computeTotals(list.map((s) => s.balances)));
});
/// Entries of one day. The key must be a date at midnight (local time).
final dayEntriesProvider =
    StreamProvider.family<List<JournalItem>, DateTime>((ref, day) {
  return ref.watch(journalRepositoryProvider).watchDay(day);
});

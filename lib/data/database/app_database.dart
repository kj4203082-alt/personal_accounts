import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import '../models/balance.dart';
import '../models/enums.dart';
import 'tables.dart';
part 'app_database.g.dart';
@DriftDatabase(tables: [Persons, LedgerEntries, AppSettings])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? driftDatabase(name: 'accounts'));
  @override
  int get schemaVersion => 1;
  @override
  MigrationStrategy get migration => MigrationStrategy(
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
  /// Balance of one person per currency (smallest unit).
  Future<Map<Currency, int>> balancesOf(int personId) async {
    final rows = await (select(ledgerEntries)
          ..where((t) => t.personId.equals(personId)))
        .get();
    return computeBalances(rows.map((r) => (
          type: r.type,
          currency: r.currency,
          amount: r.amount,
          voided: r.voided,
        )));
  }
  /// Next document number of a section; starts at 1001.
  /// Use only inside a transaction together with saving the row (step 4).
  Future<int> nextDocNo(Section section) async {
    final maxDoc = ledgerEntries.docNo.max();
    final row = await (selectOnly(ledgerEntries)
          ..addColumns([maxDoc])
          ..where(ledgerEntries.section.equalsValue(section)))
        .getSingle();
    return (row.read(maxDoc) ?? 1000) + 1;
  }
}

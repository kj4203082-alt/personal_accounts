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
  int get schemaVersion => 2;
  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(ledgerEntries, ledgerEntries.commission);
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
  Future<Map<Currency, int>> balancesOf(int personId) async {
    final rows = await (select(ledgerEntries)
          ..where((t) => t.personId.equals(personId)))
        .get();
    return computeBalances(rows.map((r) => (
          type: r.type,
          currency: r.currency,
          amount: r.amount,
          commission: r.commission,
          voided: r.voided,
        )));
  }
  Future<int> nextDocNo(Section section) async {
    final maxDoc = ledgerEntries.docNo.max();
    final row = await (selectOnly(ledgerEntries)
          ..addColumns([maxDoc])
          ..where(ledgerEntries.section.equalsValue(section)))
        .getSingle();
    return (row.read(maxDoc) ?? 1000) + 1;
  }
}

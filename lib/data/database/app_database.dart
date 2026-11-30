import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import '../models/balance.dart';
import '../models/enums.dart';
import 'tables.dart';
part 'app_database.g.dart';
@DriftDatabase(tables: [Persons, LedgerEntries, AppSettings, CardEntries])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? driftDatabase(name: 'accounts'));
  @override
  int get schemaVersion => 6;
  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(ledgerEntries, ledgerEntries.commission);
          }
          if (from < 3) {
            await m.createTable(cardEntries);
          } else if (from < 4) {
            await m.addColumn(cardEntries, cardEntries.location);
          }
          if (from < 5) {
            await m.addColumn(cardEntries, cardEntries.groupId);
          }
          if (from < 6) {
            await m.addColumn(ledgerEntries, ledgerEntries.location);
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
  bool _closed = false;

  /// Closing twice is harmless (restore closes the database itself and the
  /// provider closes it again when it is disposed).
  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await super.close();
  }

  /// Writes a consistent copy of the whole database to [target], even while
  /// the app is in use. [target] must not exist.
  Future<void> exportTo(File target) async {
    if (await target.exists()) await target.delete();
    await customStatement('VACUUM INTO ?', [target.path]);
  }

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

  /// Next card-reader document number; starts at 1001, independent from
  /// hawala and khoraka.
  Future<int> nextCardDocNo(int groupId) async {
    final maxDoc = cardEntries.docNo.max();
    final row = await (selectOnly(cardEntries)
          ..addColumns([maxDoc])
          ..where(cardEntries.groupId.equals(groupId)))
        .getSingle();
    return (row.read(maxDoc) ?? 1000) + 1;
  }
}


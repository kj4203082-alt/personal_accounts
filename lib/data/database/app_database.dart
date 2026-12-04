import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../models/balance.dart';
import '../models/enums.dart';
import 'tables.dart';
part 'app_database.g.dart';

/// Data tables whose every change must reach the Google Drive backup.
const syncedTables = ['persons', 'ledger_entries', 'card_entries', 'app_settings'];

/// SQL triggers that record every insert/update/delete of the data tables
/// in sync_queue, inside the same transaction as the change itself.
///
/// Settings written by the backup/sync code itself (keys starting with
/// `backup_` or `sync_`) are not recorded, otherwise every backup would
/// queue the next one.
List<String> syncTriggerStatements() {
  final out = <String>[];
  for (final table in syncedTables) {
    for (final op in ['insert', 'update', 'delete']) {
      final row = op == 'delete' ? 'OLD' : 'NEW';
      final when = table == 'app_settings'
          ? 'WHEN $row."key" NOT LIKE \'backup\\_%\' ESCAPE \'\\\' '
              'AND $row."key" NOT LIKE \'sync\\_%\' ESCAPE \'\\\' '
          : '';
      out.add(
        'CREATE TRIGGER IF NOT EXISTS sync_${table}_$op '
        'AFTER ${op.toUpperCase()} ON $table $when'
        'BEGIN INSERT INTO sync_queue (changed_table, operation) '
        "VALUES ('$table', '$op'); END",
      );
    }
  }
  return out;
}

@DriftDatabase(
  tables: [Persons, LedgerEntries, AppSettings, CardEntries, SyncQueue],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'accounts'));
  @override
  int get schemaVersion => 9;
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
      if (from < 7) {
        await m.addColumn(ledgerEntries, ledgerEntries.referenceNo);
      }
      if (from < 8) {
        // Only a new table; no existing table or row is changed.
        await m.createTable(syncQueue);
      }
      if (from < 9) {
        // Only adds a nullable column; existing customers keep every value
        // and simply have no location yet. No row is rewritten.
        await m.addColumn(persons, persons.location);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      // Idempotent: makes sure every change is queued for backup.
      for (final sql in syncTriggerStatements()) {
        await customStatement(sql);
      }
    },
  );

  /// Number of changes waiting to be backed up.
  Future<int> pendingSyncCount() async {
    final count = syncQueue.id.count();
    final row = await (selectOnly(syncQueue)..addColumns([count])).getSingle();
    return row.read(count) ?? 0;
  }

  /// Highest queue id right now; changes up to it go into the next backup.
  Future<int> lastSyncQueueId() async {
    final maxId = syncQueue.id.max();
    final row = await (selectOnly(syncQueue)..addColumns([maxId])).getSingle();
    return row.read(maxId) ?? 0;
  }

  /// Removes queued changes that are now in a successful backup. Changes
  /// made while uploading have higher ids and stay queued.
  Future<void> clearSyncQueueUpTo(int id) =>
      (delete(syncQueue)..where((q) => q.id.isSmallerOrEqualValue(id))).go();

  /// Removes every queued change (after a restore: the restored data is the
  /// backup itself, so nothing is pending).
  Future<void> clearSyncQueue() => delete(syncQueue).go();

  /// Rows of real data (people, ledger entries, card reader entries).
  /// Zero means a fresh/empty install.
  Future<int> dataRowCount() async {
    final row = await customSelect(
      'SELECT (SELECT COUNT(*) FROM persons) + '
      '(SELECT COUNT(*) FROM ledger_entries) + '
      '(SELECT COUNT(*) FROM card_entries) AS c',
      readsFrom: {persons, ledgerEntries, cardEntries},
    ).getSingle();
    return row.read<int>('c');
  }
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
    final rows = await (select(
      ledgerEntries,
    )..where((t) => t.personId.equals(personId))).get();
    return computeBalances(
      rows.map(
        (r) => (
          type: r.type,
          currency: r.currency,
          amount: r.amount,
          commission: r.commission,
          voided: r.voided,
        ),
      ),
    );
  }

  Future<int> nextDocNo(Section section) async {
    final maxDoc = ledgerEntries.docNo.max();
    final row =
        await (selectOnly(ledgerEntries)
              ..addColumns([maxDoc])
              ..where(ledgerEntries.section.equalsValue(section)))
            .getSingle();
    return (row.read(maxDoc) ?? 1000) + 1;
  }

  /// Next card-reader document number; starts at 1001, independent from
  /// hawala and khoraka.
  Future<int> nextCardDocNo() async {
    final maxDoc = cardEntries.docNo.max();
    final row = await (selectOnly(
      cardEntries,
    )..addColumns([maxDoc])).getSingle();
    return (row.read(maxDoc) ?? 1000) + 1;
  }
}


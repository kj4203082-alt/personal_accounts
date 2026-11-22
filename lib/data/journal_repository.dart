import 'package:drift/drift.dart';
import 'database/app_database.dart';
/// One entry with the name of its person, for the daily journal.
class JournalItem {
  const JournalItem(this.entry, this.personName);
  final LedgerEntry entry;
  final String personName;
}
class JournalRepository {
  JournalRepository(this.db);
  final AppDatabase db;
  /// All entries of one local calendar day (both sections), newest first.
  /// Voided entries are included; the caller decides how to show them.
  Stream<List<JournalItem>> watchDay(DateTime day) {
    final start = DateTime(day.year, day.month, day.day);
    final end = DateTime(day.year, day.month, day.day + 1);
    final query = db.select(db.ledgerEntries).join([
      innerJoin(
        db.persons,
        db.persons.id.equalsExp(db.ledgerEntries.personId),
      ),
    ])
      ..where(
        db.ledgerEntries.occurredAt.isBiggerOrEqualValue(start) &
            db.ledgerEntries.occurredAt.isSmallerThanValue(end),
      )
      ..orderBy([
        OrderingTerm.desc(db.ledgerEntries.occurredAt),
        OrderingTerm.desc(db.ledgerEntries.id),
      ]);
    return query.watch().map(
          (rows) => [
            for (final row in rows)
              JournalItem(
                row.readTable(db.ledgerEntries),
                row.readTable(db.persons).name,
              ),
          ],
        );
  }
}

import 'package:drift/drift.dart';

import 'database/app_database.dart';

/// A card-reader entry with its running balance up to and including it.
class CardEntryRow {
  const CardEntryRow(this.entry, this.runningTotal);

  final CardEntry entry;

  /// Sum of all non-voided amounts from the first entry up to this one.
  final int runningTotal;
}

class CardRepository {
  CardRepository(this.db);

  final AppDatabase db;

  /// Saves one card-reader withdrawal with an automatic document number.
  Future<CardEntry> addEntry({
    int groupId = 1,
    required String cardNo,
    required String holderName,
    String fatherName = '',
    required int amount,
    String location = '',
    String description = '',
    DateTime? at,
  }) async {
    if (amount <= 0) {
      throw ArgumentError.value(amount, 'amount', 'must be positive');
    }
    final name = holderName.trim();
    if (name.isEmpty) {
      throw ArgumentError.value(holderName, 'holderName', 'must not be empty');
    }
    return db.transaction(() async {
      final docNo = await db.nextCardDocNo(groupId);
      final id = await db.into(db.cardEntries).insert(
            CardEntriesCompanion.insert(
              docNo: docNo,
              groupId: Value(groupId),
              cardNo: cardNo.trim(),
              holderName: name,
              fatherName: Value(fatherName.trim()),
              amount: amount,
              location: Value(location.trim()),
              description: Value(description.trim()),
              occurredAt: at ?? DateTime.now(),
            ),
          );
      return (db.select(db.cardEntries)..where((e) => e.id.equals(id)))
          .getSingle();
    });
  }

  /// Updates the details of an existing card-reader entry.
  Future<void> updateEntry({
    required int entryId,
    required String cardNo,
    required String holderName,
    String fatherName = '',
    required int amount,
    String location = '',
    String description = '',
  }) async {
    if (amount <= 0) {
      throw ArgumentError.value(amount, 'amount', 'must be positive');
    }
    final name = holderName.trim();
    if (name.isEmpty) {
      throw ArgumentError.value(holderName, 'holderName', 'must not be empty');
    }
    final updated = await (db.update(db.cardEntries)
          ..where((e) => e.id.equals(entryId) & e.voided.equals(false)))
        .write(
      CardEntriesCompanion(
        cardNo: Value(cardNo.trim()),
        holderName: Value(name),
        fatherName: Value(fatherName.trim()),
        amount: Value(amount),
        location: Value(location.trim()),
        description: Value(description.trim()),
      ),
    );
    if (updated == 0) {
      throw StateError('ثبت پیدا نشد یا قبلاً باطل شده است.');
    }
  }  /// Voids an entry. It stays in the database but is not counted.
  Future<void> voidEntry(int entryId, {String? reason}) async {
    await (db.update(db.cardEntries)
          ..where((e) => e.id.equals(entryId) & e.voided.equals(false)))
        .write(
      CardEntriesCompanion(
        voided: const Value(true),
        voidedAt: Value(DateTime.now()),
        voidReason: Value(reason),
      ),
    );
  }

  /// All entries, oldest first, each with its running total
  /// (the "remaining" / Ø¨Ø§Ù‚ÛŒÙ…Ø§Ù†Ø¯Ù‡ column, matching the proposal).
  Future<List<CardEntryRow>> allWithRunningTotal([int? groupId]) async {
    final query = db.select(db.cardEntries)
      ..orderBy([(e) => OrderingTerm.asc(e.occurredAt)]);
    if (groupId != null) {
      query.where((e) => e.groupId.equals(groupId));
    }
    final rows = await query.get();
    var total = 0;
    final result = <CardEntryRow>[];
    for (final e in rows) {
      if (!e.voided) total += e.amount;
      result.add(CardEntryRow(e, total));
    }
    return result;
  }
  Stream<List<CardEntryRow>> watchAll(int groupId) {
    return db
        .customSelect('SELECT 1', readsFrom: {db.cardEntries})
        .watch()
        .asyncMap((_) async {
      final list = await allWithRunningTotal(groupId);
      return list.reversed.toList();
    });
  }
  Stream<int> watchCombinedTotal() {
    return db
        .customSelect('SELECT 1', readsFrom: {db.cardEntries})
        .watch()
        .asyncMap((_) => currentTotal());
  }
  Future<int> currentTotal() async {
    final list = await allWithRunningTotal();
    return list.isEmpty ? 0 : list.last.runningTotal;
  }
}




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
      final docNo = await db.nextCardDocNo();
      final id = await db
          .into(db.cardEntries)
          .insert(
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
      return (db.select(
        db.cardEntries,
      )..where((e) => e.id.equals(id))).getSingle();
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
    /// New date and time, only when the user changed it; null keeps the
    /// original timestamp.
    DateTime? occurredAt,
  }) async {
    if (amount <= 0) {
      throw ArgumentError.value(amount, 'amount', 'must be positive');
    }
    final name = holderName.trim();
    if (name.isEmpty) {
      throw ArgumentError.value(holderName, 'holderName', 'must not be empty');
    }
    final updated =
        await (db.update(
          db.cardEntries,
        )..where((e) => e.id.equals(entryId) & e.voided.equals(false))).write(
          CardEntriesCompanion(
            cardNo: Value(cardNo.trim()),
            holderName: Value(name),
            fatherName: Value(fatherName.trim()),
            amount: Value(amount),
            location: Value(location.trim()),
            description: Value(description.trim()),
            occurredAt: occurredAt == null
                ? const Value.absent()
                : Value(occurredAt),
          ),
        );
    if (updated == 0) {
      throw StateError('ثبت پیدا نشد یا قبلاً باطل شده است.');
    }
  }

  /// Voids an entry. It stays in the database but is not counted.
  Future<void> voidEntry(int entryId, {String? reason}) async {
    await (db.update(
      db.cardEntries,
    )..where((e) => e.id.equals(entryId) & e.voided.equals(false))).write(
      CardEntriesCompanion(
        voided: const Value(true),
        voidedAt: Value(DateTime.now()),
        voidReason: Value(reason),
      ),
    );
  }

  /// Permanently deletes a card-reader entry, but only one that is already
  /// voided (voided entries are not counted, so totals do not change).
  /// Returns false and deletes nothing when the entry is not voided.
  Future<bool> deleteVoidedEntry(int entryId) async {
    final deleted = await (db.delete(db.cardEntries)
          ..where((e) => e.id.equals(entryId) & e.voided.equals(true)))
        .go();
    return deleted > 0;
  }

  /// Location of the most recent entry for this exact card number (any
  /// group), used to pre-fill a new entry for the same card holder. A newer
  /// entry with a different location therefore "updates" it. Null when the
  /// card is new or never had a location.
  Future<String?> lastLocationForCard(String cardNo) async {
    final card = cardNo.trim();
    if (card.isEmpty) return null;
    final last = await (db.select(db.cardEntries)
          ..where((e) =>
              e.cardNo.equals(card) &
              e.voided.equals(false) &
              e.location.trim().equals('').not())
          ..orderBy([
            (e) => OrderingTerm.desc(e.occurredAt),
            (e) => OrderingTerm.desc(e.id),
          ])
          ..limit(1))
        .getSingleOrNull();
    final value = last?.location.trim();
    return (value == null || value.isEmpty) ? null : value;
  }

  /// Entries of one group (or all groups when null), oldest first.
  SimpleSelectStatement<$CardEntriesTable, CardEntry> _query([int? groupId]) {
    final query = db.select(db.cardEntries)
      ..orderBy([
        (e) => OrderingTerm.asc(e.occurredAt),
        (e) => OrderingTerm.asc(e.id),
      ]);
    if (groupId != null) {
      query.where((e) => e.groupId.equals(groupId));
    }
    return query;
  }

  /// Adds the running total (the "remaining" / باقیمانده column of the
  /// proposal) to entries given oldest first. Voided entries are not counted.
  static List<CardEntryRow> withRunningTotal(List<CardEntry> rows) {
    var total = 0;
    return [
      for (final e in rows)
        CardEntryRow(e, total += e.voided ? 0 : e.amount),
    ];
  }

  /// All entries, oldest first, each with its running total.
  Future<List<CardEntryRow>> allWithRunningTotal([int? groupId]) async =>
      withRunningTotal(await _query(groupId).get());

  /// Entries of one group, newest first, updated after every change.
  ///
  /// The rows come straight from drift's watched query and are mapped
  /// synchronously. Re-querying inside `asyncMap` (the previous approach)
  /// lost the update when the list page was hidden behind the form page:
  /// Riverpod pauses hidden pages' subscriptions, and the paused `asyncMap`
  /// never delivered the new rows, so they only appeared after a restart.
  Stream<List<CardEntryRow>> watchAll(int groupId) => _query(groupId)
      .watch()
      .map((rows) => withRunningTotal(rows).reversed.toList());

  /// Total of all groups (card-reader home), updated after every change.
  Stream<int> watchCombinedTotal() => _query().watch().map(_totalOf);

  Future<int> currentTotal() async => _totalOf(await _query().get());

  static int _totalOf(List<CardEntry> rows) => rows.fold(
        0,
        (sum, e) => e.voided ? sum : sum + e.amount,
      );
}

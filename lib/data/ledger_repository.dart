import 'package:drift/drift.dart';
import 'database/app_database.dart';
import 'models/balance.dart';
import 'models/enums.dart';
class PersonSummary {
  const PersonSummary(this.person, this.balances);
  final Person person;

  final Map<Currency, int> balances;
}

String normalizeName(String raw) => raw.trim().replaceAll(RegExp(r'\s+'), ' ');
class LedgerRepository {
  LedgerRepository(this.db);
  final AppDatabase db;
  Future<int> getOrCreatePerson(
    Section section,
    String rawName, {
    String? phone,
  }) async {
    final name = normalizeName(rawName);
    if (name.isEmpty) {
      throw ArgumentError.value(rawName, 'rawName', 'name must not be empty');
    }
    return db.transaction(() async {
      final existing = await (db.select(db.persons)
            ..where((p) => p.section.equalsValue(section) & p.name.equals(name)))
          .getSingleOrNull();
      if (existing != null) return existing.id;
      return db.into(db.persons).insert(
            PersonsCompanion.insert(
              section: section,
              name: name,
              phone: Value(phone),
            ),
          );
    });
  }

  Future<LedgerEntry> addEntry({
    required int personId,
    required Section section,
    required TxType type,
    required Currency currency,
    required int amount,
    int commission = 0,
    String description = '',
    String location = '',
    String referenceNo = '',
    DateTime? at,
  }) async {
    if (amount <= 0) {
      throw ArgumentError.value(amount, 'amount', 'must be positive');
    }
    if (commission < 0) {
      throw ArgumentError.value(commission, 'commission', 'must not be negative');
    }
    if (section == Section.khoraka && commission != 0) {
      throw ArgumentError.value(
        commission,
        'commission',
        'khoraka has no commission',
      );
    }
    if (section == Section.khoraka && currency != Currency.afn) {
      throw ArgumentError.value(
        currency,
        'currency',
        'khoraka supports only AFN',
      );
    }
    return db.transaction(() async {
      final person = await (db.select(db.persons)
            ..where((p) => p.id.equals(personId)))
          .getSingleOrNull();
      if (person == null || person.section != section) {
        throw ArgumentError.value(
          personId,
          'personId',
          'person not found in this section',
        );
      }
      final docNo = await db.nextDocNo(section);
      final id = await db.into(db.ledgerEntries).insert(
            LedgerEntriesCompanion.insert(
              personId: personId,
              section: section,
              type: type,
              currency: currency,
              amount: amount,
              commission: Value(commission),
              description: Value(description.trim()),
              location: Value(location.trim()),
      referenceNo: Value(referenceNo.trim()),
              docNo: docNo,
              occurredAt: at ?? DateTime.now(),
            ),
          );
      return (db.select(db.ledgerEntries)..where((e) => e.id.equals(id)))
          .getSingle();
    });
  }
  /// Updates an existing non-voided entry without changing its document number or date.
  Future<void> updateEntry({
    required int entryId,
    required int personId,
    required Section section,
    required TxType type,
    required Currency currency,
    required int amount,
    int commission = 0,
    String description = '',
    String location = '',
    String referenceNo = '',
  }) async {
    if (amount <= 0) {
      throw ArgumentError.value(amount, 'amount', 'must be positive');
    }
    if (commission < 0) {
      throw ArgumentError.value(commission, 'commission', 'must not be negative');
    }
    if (section == Section.khoraka && commission != 0) {
      throw ArgumentError.value(commission, 'commission', 'khoraka has no commission');
    }
    if (section == Section.khoraka && currency != Currency.afn) {
      throw ArgumentError.value(currency, 'currency', 'khoraka supports only AFN');
    }
    await db.transaction(() async {
      final person = await (db.select(db.persons)
            ..where((p) => p.id.equals(personId)))
          .getSingleOrNull();
      if (person == null || person.section != section) {
        throw ArgumentError.value(personId, 'personId', 'person not found in this section');
      }
      final existing = await (db.select(db.ledgerEntries)
            ..where((e) => e.id.equals(entryId)))
          .getSingleOrNull();
      if (existing == null || existing.voided || existing.section != section) {
        throw StateError('Entry cannot be edited.');
      }
      await (db.update(db.ledgerEntries)
            ..where((e) => e.id.equals(entryId) & e.voided.equals(false)))
          .write(
        LedgerEntriesCompanion(
          personId: Value(personId),
          type: Value(type),
          currency: Value(currency),
          amount: Value(amount),
          commission: Value(commission),
          description: Value(description.trim()),
          location: Value(location.trim()),
          referenceNo: Value(referenceNo.trim()),
        ),
      );
    });
  }  /// Voids an entry. It stays in the database but is not counted.
  Future<void> voidEntry(int entryId, {String? reason}) async {
    await (db.update(db.ledgerEntries)
          ..where((e) => e.id.equals(entryId) & e.voided.equals(false)))
        .write(
      LedgerEntriesCompanion(
        voided: const Value(true),
        voidedAt: Value(DateTime.now()),
        voidReason: Value(reason),
      ),
    );
  }

  Future<List<PersonSummary>> personSummaries(Section section) async {
    final people = await (db.select(db.persons)
          ..where((p) => p.section.equalsValue(section))
          ..orderBy([(p) => OrderingTerm.asc(p.name)]))
        .get();
    final entries = await (db.select(db.ledgerEntries)
          ..where((e) => e.section.equalsValue(section)))
        .get();
    final byPerson = <int, List<BalanceInput>>{};
    for (final e in entries) {
      byPerson.putIfAbsent(e.personId, () => []).add((
        type: e.type,
        currency: e.currency,
        amount: e.amount,
        commission: e.commission,
        voided: e.voided,
      ));
    }
    return [
      for (final p in people)
        PersonSummary(p, computeBalances(byPerson[p.id] ?? const [])),
    ];
  }
  /// Like [personSummaries] but emits again after any change.
  Stream<List<PersonSummary>> watchPersonSummaries(Section section) {
    return db
        .customSelect(
          'SELECT 1',
          readsFrom: {db.persons, db.ledgerEntries},
        )
        .watch()
        .asyncMap((_) => personSummaries(section));
  }

  Stream<List<LedgerEntry>> watchEntriesOf(int personId) {
    return (db.select(db.ledgerEntries)
          ..where((e) => e.personId.equals(personId))
          ..orderBy([
            (e) => OrderingTerm.desc(e.occurredAt),
            (e) => OrderingTerm.desc(e.id),
          ]))
        .watch();
  }

  /// Fetches one ledger entry by id.
  Future<LedgerEntry> getEntry(int id) =>
      (db.select(db.ledgerEntries)..where((e) => e.id.equals(id))).getSingle();  /// Fetches one person by id (with their phone, if any).
  Future<Person> getPerson(int id) =>
      (db.select(db.persons)..where((p) => p.id.equals(id))).getSingle();

  /// Sets or clears a person's phone number.
  Future<void> updatePhone(int personId, String? phone) async {
    await (db.update(db.persons)..where((p) => p.id.equals(personId))).write(
      PersonsCompanion(phone: Value(phone)),
    );
  }
}

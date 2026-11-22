import 'package:drift/drift.dart';
import 'database/app_database.dart';
import 'models/balance.dart';
import 'models/enums.dart';
/// A person together with the balance per currency.
class PersonSummary {
  const PersonSummary(this.person, this.balances);
  final Person person;
  /// Balance per currency in the smallest unit. Positive: credit.
  /// Negative: debt. Currencies without entries are absent.
  final Map<Currency, int> balances;
}
/// Trims and collapses inner whitespace of a person name.
String normalizeName(String raw) => raw.trim().replaceAll(RegExp(r'\s+'), ' ');
class LedgerRepository {
  LedgerRepository(this.db);
  final AppDatabase db;
  /// Returns the id of the person with this name in the section,
  /// creating the account when it does not exist.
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
  /// Saves one receive or give with an automatic document number.
  Future<LedgerEntry> addEntry({
    required int personId,
    required Section section,
    required TxType type,
    required Currency currency,
    required int amount,
    String description = '',
    DateTime? at,
  }) async {
    if (amount <= 0) {
      throw ArgumentError.value(amount, 'amount', 'must be positive');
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
              description: Value(description.trim()),
              docNo: docNo,
              occurredAt: at ?? DateTime.now(),
            ),
          );
      return (db.select(db.ledgerEntries)..where((e) => e.id.equals(id)))
          .getSingle();
    });
  }
  /// Voids an entry. It stays in the database but is not counted.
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
  /// All people of a section with their balances, sorted by name.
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
  /// Entries of one person, newest first (voided ones included).
  Stream<List<LedgerEntry>> watchEntriesOf(int personId) {
    return (db.select(db.ledgerEntries)
          ..where((e) => e.personId.equals(personId))
          ..orderBy([
            (e) => OrderingTerm.desc(e.occurredAt),
            (e) => OrderingTerm.desc(e.id),
          ]))
        .watch();
  }
}

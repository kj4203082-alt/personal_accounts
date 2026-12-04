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

  /// Renames a customer (all their entries follow, since entries point to
  /// the customer). Throws [StateError] with a readable message when the
  /// name is empty or another customer in the same section already has it.
  Future<void> renamePerson(int personId, String rawName) async {
    final name = normalizeName(rawName);
    if (name.isEmpty) throw StateError('نام نباید خالی باشد.');
    if (name.length > 100) throw StateError('نام خیلی طولانی است.');
    await db.transaction(() async {
      final person = await (db.select(db.persons)
            ..where((p) => p.id.equals(personId)))
          .getSingleOrNull();
      if (person == null) throw StateError('مشتری پیدا نشد.');
      if (person.name == name) return;
      final clash = await (db.select(db.persons)
            ..where((p) =>
                p.section.equalsValue(person.section) &
                p.name.equals(name) &
                p.id.equals(personId).not()))
          .getSingleOrNull();
      if (clash != null) {
        throw StateError('مشتری دیگری با نام «$name» از قبل وجود دارد.');
      }
      await (db.update(db.persons)..where((p) => p.id.equals(personId)))
          .write(PersonsCompanion(name: Value(name)));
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
      // A location given with a new entry becomes the customer's saved
      // location, so future entries are pre-filled with it.
      final newLocation = location.trim();
      if (newLocation.isNotEmpty && newLocation != person.location) {
        await (db.update(db.persons)..where((p) => p.id.equals(personId)))
            .write(PersonsCompanion(location: Value(newLocation)));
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
  /// Updates an existing non-voided entry. The document number never
  /// changes; the date and time change only when [occurredAt] is given.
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
    /// New date and time, only when the user changed it; null keeps the
    /// original timestamp.
    DateTime? occurredAt,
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
          occurredAt: occurredAt == null
              ? const Value.absent()
              : Value(occurredAt),
        ),
      );
    });
  }

  /// Number of entries of [personId] that are not voided.
  Future<int> activeEntryCount(int personId) async {
    final count = db.ledgerEntries.id.count();
    final row = await (db.selectOnly(db.ledgerEntries)
          ..addColumns([count])
          ..where(
            db.ledgerEntries.personId.equals(personId) &
                db.ledgerEntries.voided.equals(false),
          ))
        .getSingle();
    return row.read(count) ?? 0;
  }

  /// Permanently deletes a person with all their details and entries, so
  /// they no longer appear in lists, the journal or PDF reports. Allowed
  /// only when every entry of the person is voided (nothing still counts);
  /// returns false and deletes nothing otherwise.
  Future<bool> deletePersonIfAllVoided(int personId) {
    return db.transaction(() async {
      if (await activeEntryCount(personId) > 0) return false;
      await (db.delete(db.ledgerEntries)
            ..where((e) => e.personId.equals(personId)))
          .go();
      final deleted = await (db.delete(db.persons)
            ..where((p) => p.id.equals(personId)))
          .go();
      return deleted > 0;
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

  /// The customer's location for pre-filling new entries: the saved one, or
  /// (for customers from before locations were saved per customer) the
  /// location of their most recent active entry that has one. Read-only.
  Future<String?> savedLocation(int personId) async {
    final person = await (db.select(db.persons)
          ..where((p) => p.id.equals(personId)))
        .getSingleOrNull();
    if (person == null) return null;
    final saved = person.location?.trim();
    if (saved != null && saved.isNotEmpty) return saved;
    final last = await (db.select(db.ledgerEntries)
          ..where((e) =>
              e.personId.equals(personId) &
              e.voided.equals(false) &
              e.location.trim().equals('').not())
          ..orderBy([
            (e) => OrderingTerm.desc(e.occurredAt),
            (e) => OrderingTerm.desc(e.id),
          ])
          ..limit(1))
        .getSingleOrNull();
    final fromEntry = last?.location.trim();
    return (fromEntry == null || fromEntry.isEmpty) ? null : fromEntry;
  }

  /// Saves the customer's location / address in place (the customer has one
  /// location; a new value replaces the old one). Empty clears it.
  Future<void> updateLocation(int personId, String? location) async {
    final value = location?.trim();
    await (db.update(db.persons)..where((p) => p.id.equals(personId))).write(
      PersonsCompanion(
        location: Value(value == null || value.isEmpty ? null : value),
      ),
    );
  }
}

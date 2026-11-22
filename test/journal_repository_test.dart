import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/data/database/app_database.dart';
import 'package:personal_accounts/data/journal_repository.dart';
import 'package:personal_accounts/data/ledger_repository.dart';
import 'package:personal_accounts/data/models/enums.dart';
void main() {
  late AppDatabase db;
  late LedgerRepository ledger;
  late JournalRepository journal;
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    ledger = LedgerRepository(db);
    journal = JournalRepository(db);
  });
  tearDown(() async => db.close());
  Future<LedgerEntry> add(
    Section section,
    String name,
    DateTime at, {
    TxType type = TxType.receive,
  }) async {
    final id = await ledger.getOrCreatePerson(section, name);
    return ledger.addEntry(
      personId: id,
      section: section,
      type: type,
      currency: Currency.afn,
      amount: 100,
      at: at,
    );
  }
  test('only entries of the chosen day, newest first', () async {
    await add(Section.hawala, 'A', DateTime(2026, 11, 21, 23, 59));
    await add(Section.hawala, 'B', DateTime(2026, 11, 22, 0, 0));
    await add(Section.hawala, 'C', DateTime(2026, 11, 22, 23, 59));
    await add(Section.hawala, 'D', DateTime(2026, 11, 23, 0, 0));
    final items = await journal.watchDay(DateTime(2026, 11, 22)).first;
    expect(items.map((i) => i.personName).toList(), ['C', 'B']);
  });
  test('both sections appear in one list with person names', () async {
    await add(Section.hawala, 'Ahmad', DateTime(2026, 11, 22, 10, 0));
    await add(Section.khoraka, 'Mahmoud', DateTime(2026, 11, 22, 11, 0));
    final items = await journal.watchDay(DateTime(2026, 11, 22)).first;
    expect(items.length, 2);
    expect(items.first.personName, 'Mahmoud');
    expect(items.first.entry.section, Section.khoraka);
    expect(items.last.personName, 'Ahmad');
    expect(items.last.entry.section, Section.hawala);
  });
  test('entries are ordered by time', () async {
    await add(Section.hawala, 'A', DateTime(2026, 11, 22, 9, 0));
    await add(Section.hawala, 'B', DateTime(2026, 11, 22, 15, 0));
    await add(Section.hawala, 'C', DateTime(2026, 11, 22, 12, 0));
    final items = await journal.watchDay(DateTime(2026, 11, 22)).first;
    expect(items.map((i) => i.entry.occurredAt.hour).toList(), [15, 12, 9]);
  });
  test('voided entries are included and flagged', () async {
    final e = await add(Section.hawala, 'A', DateTime(2026, 11, 22, 10, 0));
    await ledger.voidEntry(e.id);
    final items = await journal.watchDay(DateTime(2026, 11, 22)).first;
    expect(items.single.entry.voided, isTrue);
  });
  test('a day without entries gives an empty list', () async {
    final items = await journal.watchDay(DateTime(2026, 11, 22)).first;
    expect(items, isEmpty);
  });
}

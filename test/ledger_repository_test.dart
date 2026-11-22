import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/data/database/app_database.dart';
import 'package:personal_accounts/data/ledger_repository.dart';
import 'package:personal_accounts/data/models/enums.dart';
void main() {
  late AppDatabase db;
  late LedgerRepository repo;
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = LedgerRepository(db);
  });
  tearDown(() async => db.close());
  test('same name gives the same person, even with extra spaces', () async {
    final a = await repo.getOrCreatePerson(Section.hawala, 'Ahmad Khan');
    final b = await repo.getOrCreatePerson(Section.hawala, '  Ahmad   Khan ');
    expect(a, b);
  });
  test('commission is saved and charged to the person', () async {
    final id = await repo.getOrCreatePerson(Section.hawala, 'Ahmad');
    final e = await repo.addEntry(
      personId: id,
      section: Section.hawala,
      type: TxType.receive,
      currency: Currency.afn,
      amount: 10000,
      commission: 150,
    );
    expect(e.commission, 150);
    final list = await repo.personSummaries(Section.hawala);
    expect(list.single.balances[Currency.afn], 9850);
  });
  test('khoraka rejects commission, negative commission is rejected', () async {
    final h = await repo.getOrCreatePerson(Section.hawala, 'A');
    final k = await repo.getOrCreatePerson(Section.khoraka, 'B');
    expect(
      repo.addEntry(
        personId: k,
        section: Section.khoraka,
        type: TxType.give,
        currency: Currency.afn,
        amount: 100,
        commission: 10,
      ),
      throwsArgumentError,
    );
    expect(
      repo.addEntry(
        personId: h,
        section: Section.hawala,
        type: TxType.give,
        currency: Currency.afn,
        amount: 100,
        commission: -1,
      ),
      throwsArgumentError,
    );
  });
  test('hawala and khoraka balances are never mixed', () async {
    final h = await repo.getOrCreatePerson(Section.hawala, 'Ahmad');
    final k = await repo.getOrCreatePerson(Section.khoraka, 'Ahmad');
    await repo.addEntry(
      personId: h,
      section: Section.hawala,
      type: TxType.receive,
      currency: Currency.afn,
      amount: 5000,
    );
    await repo.addEntry(
      personId: k,
      section: Section.khoraka,
      type: TxType.give,
      currency: Currency.afn,
      amount: 1250,
    );
    final hawala = await repo.personSummaries(Section.hawala);
    final khoraka = await repo.personSummaries(Section.khoraka);
    expect(hawala.single.balances[Currency.afn], 5000);
    expect(khoraka.single.balances[Currency.afn], -1250);
  });
  test('same name in another section is another person', () async {
    final a = await repo.getOrCreatePerson(Section.hawala, 'Ahmad');
    final b = await repo.getOrCreatePerson(Section.khoraka, 'Ahmad');
    expect(a, isNot(b));
  });
  test('empty name is rejected', () async {
    expect(repo.getOrCreatePerson(Section.hawala, '   '), throwsArgumentError);
  });
  test('document numbers start at 1001 and are separate per section', () async {
    final h = await repo.getOrCreatePerson(Section.hawala, 'A');
    final k = await repo.getOrCreatePerson(Section.khoraka, 'B');
    final e1 = await repo.addEntry(
      personId: h,
      section: Section.hawala,
      type: TxType.receive,
      currency: Currency.afn,
      amount: 1000,
    );
    final e2 = await repo.addEntry(
      personId: h,
      section: Section.hawala,
      type: TxType.give,
      currency: Currency.usd,
      amount: 500,
    );
    final k1 = await repo.addEntry(
      personId: k,
      section: Section.khoraka,
      type: TxType.give,
      currency: Currency.afn,
      amount: 1250,
    );
    expect(e1.docNo, 1001);
    expect(e2.docNo, 1002);
    expect(k1.docNo, 1001);
  });
  test('balance: receive 1000 USD and give 300 USD is 700 USD', () async {
    final id = await repo.getOrCreatePerson(Section.hawala, 'Ahmad');
    await repo.addEntry(
      personId: id,
      section: Section.hawala,
      type: TxType.receive,
      currency: Currency.usd,
      amount: 100000,
    );
    await repo.addEntry(
      personId: id,
      section: Section.hawala,
      type: TxType.give,
      currency: Currency.usd,
      amount: 30000,
    );
    final list = await repo.personSummaries(Section.hawala);
    expect(list.single.balances[Currency.usd], 70000);
  });
  test('person without entries has no balances', () async {
    await repo.getOrCreatePerson(Section.hawala, 'New');
    final list = await repo.personSummaries(Section.hawala);
    expect(list.single.balances, isEmpty);
  });
  test('voided entry is kept but not counted', () async {
    final id = await repo.getOrCreatePerson(Section.hawala, 'Ahmad');
    final e = await repo.addEntry(
      personId: id,
      section: Section.hawala,
      type: TxType.receive,
      currency: Currency.afn,
      amount: 1000,
    );
    await repo.addEntry(
      personId: id,
      section: Section.hawala,
      type: TxType.receive,
      currency: Currency.afn,
      amount: 500,
    );
    await repo.voidEntry(e.id, reason: 'typo');
    await repo.voidEntry(e.id); // voiding twice is harmless
    final list = await repo.personSummaries(Section.hawala);
    expect(list.single.balances[Currency.afn], 500);
    final rows = await db.select(db.ledgerEntries).get();
    expect(rows.length, 2);
    expect(rows.firstWhere((r) => r.id == e.id).voided, isTrue);
  });
  test('invalid entries are rejected', () async {
    final h = await repo.getOrCreatePerson(Section.hawala, 'A');
    final k = await repo.getOrCreatePerson(Section.khoraka, 'B');
    // zero amount
    expect(
      repo.addEntry(
        personId: h,
        section: Section.hawala,
        type: TxType.receive,
        currency: Currency.afn,
        amount: 0,
      ),
      throwsArgumentError,
    );
    // khoraka supports only AFN
    expect(
      repo.addEntry(
        personId: k,
        section: Section.khoraka,
        type: TxType.receive,
        currency: Currency.usd,
        amount: 100,
      ),
      throwsArgumentError,
    );
    // person belongs to another section
    expect(
      repo.addEntry(
        personId: h,
        section: Section.khoraka,
        type: TxType.receive,
        currency: Currency.afn,
        amount: 100,
      ),
      throwsArgumentError,
    );
  });
}

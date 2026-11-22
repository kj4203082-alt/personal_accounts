import 'package:drift/drift.dart';

import '../models/enums.dart';

class Persons extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get section => textEnum<Section>()();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  TextColumn get phone => text().nullable()();
  DateTimeColumn get createdAt =>
      dateTime().withDefault(currentDateAndTime)();

  @override
  List<Set<Column>> get uniqueKeys => [
        {section, name},
      ];
}
@DataClassName('LedgerEntry')
@TableIndex(name: 'entries_person_idx', columns: {#personId})
@TableIndex(name: 'entries_date_idx', columns: {#occurredAt})
class LedgerEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get personId => integer().references(Persons, #id)();
  TextColumn get section => textEnum<Section>()();
  TextColumn get type => textEnum<TxType>()();
  TextColumn get currency => textEnum<Currency>()();


  IntColumn get amount => integer().check(amount.isBiggerThanValue(0))();

  /// Commission in the same currency and unit (hawala only).
  /// It is always charged to the person, so it lowers the balance.
  IntColumn get commission => integer()
      .withDefault(const Constant(0))
      .check(commission.isBiggerOrEqualValue(0))();

  TextColumn get description => text().withDefault(const Constant(''))();
  IntColumn get docNo => integer()();

  DateTimeColumn get occurredAt => dateTime()();

  BoolColumn get voided => boolean().withDefault(const Constant(false))();
  DateTimeColumn get voidedAt => dateTime().nullable()();
  TextColumn get voidReason => text().nullable()();
  DateTimeColumn get createdAt =>
      dateTime().withDefault(currentDateAndTime)();

  @override
  List<Set<Column>> get uniqueKeys => [
        {section, docNo},
      ];
}
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

import 'package:drift/drift.dart';

import '../models/enums.dart';

class Persons extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get section => textEnum<Section>()();

  TextColumn get name => text().withLength(min: 1, max: 100)();

  TextColumn get phone => text().nullable()();

  /// The customer's location / address (one value, edited in place).
  /// Added in schema 9; null for customers created before that.
  TextColumn get location => text().nullable()();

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

  IntColumn get amount => integer()();

  /// Commission in the same currency and unit (hawala only).
  /// It is always charged to the person, so it lowers the balance.
  IntColumn get commission =>
      integer().withDefault(const Constant(0))();

  TextColumn get location => text().withDefault(const Constant(''))();
  TextColumn get referenceNo => text().withDefault(const Constant(''))();

  TextColumn get description =>
      text().withDefault(const Constant(''))();

  IntColumn get docNo => integer()();

  DateTimeColumn get occurredAt => dateTime()();

  BoolColumn get voided =>
      boolean().withDefault(const Constant(false))();

  DateTimeColumn get voidedAt => dateTime().nullable()();

  TextColumn get voidReason => text().nullable()();

  DateTimeColumn get createdAt =>
      dateTime().withDefault(currentDateAndTime)();

  @override
  List<String> get customConstraints => [
        'CHECK (amount > 0)',
        'CHECK (commission >= 0)',
      ];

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

/// Manual record of card-reader (POS) withdrawals.
/// Not connected to any device: the cashier types in what the card reader shows.
@DataClassName('CardEntry')
@TableIndex(name: 'card_entries_date_idx', columns: {#occurredAt})
class CardEntries extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get groupId => integer().withDefault(const Constant(1))();

  IntColumn get docNo => integer()();

  TextColumn get cardNo => text()();

  TextColumn get holderName => text()();

  TextColumn get fatherName =>
      text().withDefault(const Constant(''))();

  TextColumn get location =>
      text().withDefault(const Constant(''))();

  /// Amount in the smallest unit of AFN (always positive).
  IntColumn get amount => integer()();


  TextColumn get description =>
      text().withDefault(const Constant(''))();

  DateTimeColumn get occurredAt => dateTime()();

  BoolColumn get voided =>
      boolean().withDefault(const Constant(false))();

  DateTimeColumn get voidedAt => dateTime().nullable()();

  TextColumn get voidReason => text().nullable()();

  DateTimeColumn get createdAt =>
      dateTime().withDefault(currentDateAndTime)();

  @override
  List<String> get customConstraints => [
        'CHECK (amount > 0)',
      ];

  @override
  List<Set<Column>> get uniqueKeys => [
        {docNo},
      ];
}




/// Changes not yet backed up to Google Drive (the pending sync queue).
///
/// Rows are added by SQL triggers (see AppDatabase) in the same transaction
/// as every write to the data tables, so no change is lost even if the app
/// is killed right after saving. Rows are removed once a backup that
/// includes them has been uploaded.
@DataClassName('SyncQueueItem')
class SyncQueue extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Table that changed, e.g. ledger_entries.
  TextColumn get changedTable => text()();

  /// insert, update or delete.
  TextColumn get operation => text()();

  DateTimeColumn get createdAt =>
      dateTime().withDefault(currentDateAndTime)();
}

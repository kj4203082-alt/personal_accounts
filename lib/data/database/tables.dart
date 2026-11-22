import 'package:drift/drift.dart';

import '../models/enums.dart';

/// اشخاص (مشتریان)؛ در هر بخش نام تکراری مجاز نیست.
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

/// هر رسید یا برد یک ردیف است. هیچ ردیفی پاک نمی‌شود؛ فقط باطل می‌شود.
@DataClassName('LedgerEntry')
@TableIndex(name: 'entries_person_idx', columns: {#personId})
@TableIndex(name: 'entries_date_idx', columns: {#occurredAt})
class LedgerEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get personId => integer().references(Persons, #id)();
  TextColumn get section => textEnum<Section>()();
  TextColumn get type => textEnum<TxType>()();
  TextColumn get currency => textEnum<Currency>()();

  /// مبلغ به کوچک‌ترین واحد (همیشه مثبت).
  IntColumn get amount => integer().check(amount.isBiggerThanValue(0))();

  TextColumn get description => text().withDefault(const Constant(''))();
  IntColumn get docNo => integer()();

  /// تاریخ و ساعت ثبت. تاریخ شمسی و میلادی از همین محاسبه می‌شوند.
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

/// تنظیمات به شکل کلید و مقدار (نام و شماره و لوگو و غیره).
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}
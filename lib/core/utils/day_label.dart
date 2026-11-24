import 'package:shamsi_date/shamsi_date.dart';
import '../home_strings.dart';
import 'persian_digits.dart';
/// Shamsi date with the month name, e.g. day 18 of Aqrab 1405.
String dayLabel(DateTime date) {
  final j = Gregorian(date.year, date.month, date.day).toJalali();
  final day = toPersianDigits(j.day.toString());
  final year = toPersianDigits(j.year.toString());
  return '$day ${HomeStrings.months[j.month - 1]} $year';
}

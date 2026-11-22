import 'package:shamsi_date/shamsi_date.dart';
import 'persian_digits.dart';
String _two(int n) => n.toString().padLeft(2, '0');
/// Shamsi date with ASCII digits, e.g. 1405/08/18.
String jalaliDateAscii(DateTime dt) {
  final d = dt.toLocal();
  final j = Gregorian(d.year, d.month, d.day).toJalali();
  return '${j.year}/${_two(j.month)}/${_two(j.day)}';
}
String gregorianDate(DateTime dt) {
  final d = dt.toLocal();
  return '${d.year}-${_two(d.month)}-${_two(d.day)}';
}
String timeAscii(DateTime dt) {
  final d = dt.toLocal();
  return '${_two(d.hour)}:${_two(d.minute)}';
}
String jalaliDate(DateTime dt) => toPersianDigits(jalaliDateAscii(dt));
String timeFa(DateTime dt) => toPersianDigits(timeAscii(dt));

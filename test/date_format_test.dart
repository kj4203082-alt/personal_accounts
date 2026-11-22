import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/core/utils/date_format.dart';
import 'package:personal_accounts/core/utils/persian_digits.dart';
void main() {
  test('dates from the proposal convert correctly', () {
    expect(jalaliDateAscii(DateTime(2026, 11, 1)), '1405/08/10');
    expect(jalaliDateAscii(DateTime(2026, 11, 3)), '1405/08/12');
    expect(jalaliDateAscii(DateTime(2026, 11, 9)), '1405/08/18');
  });
  test('first day of Aban', () {
    expect(jalaliDateAscii(DateTime(2026, 10, 23)), '1405/08/01');
  });
  test('gregorian date format', () {
    expect(gregorianDate(DateTime(2026, 11, 9)), '2026-11-09');
  });
  test('time format has two digits', () {
    expect(timeAscii(DateTime(2026, 11, 9, 10, 30)), '10:30');
    expect(timeAscii(DateTime(2026, 11, 9, 7, 5)), '07:05');
  });
  test('persian digits', () {
    expect(
      toPersianDigits('1405/08/18'),
      '\u06F1\u06F4\u06F0\u06F5/\u06F0\u06F8/\u06F1\u06F8',
    );
    expect(toPersianDigits('abc'), 'abc');
  });
  test('shamsi date and time in persian digits', () {
    expect(
      jalaliDate(DateTime(2026, 11, 9)),
      '\u06F1\u06F4\u06F0\u06F5/\u06F0\u06F8/\u06F1\u06F8',
    );
    expect(timeFa(DateTime(2026, 11, 9, 10, 30)), '\u06F1\u06F0:\u06F3\u06F0');
  });
}

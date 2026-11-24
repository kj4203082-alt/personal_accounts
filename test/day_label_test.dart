import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/core/utils/day_label.dart';
void main() {
  test('9 Nov 2026 is 18 Aqrab 1405, as on the proposal cover', () {
    expect(
      dayLabel(DateTime(2026, 11, 9)),
      '\u06F1\u06F8 \u0639\u0642\u0631\u0628 \u06F1\u06F4\u06F0\u06F5',
    );
  });
  test('22 Nov 2026 is 1 Qaws 1405', () {
    expect(
      dayLabel(DateTime(2026, 11, 22)),
      '\u06F1 \u0642\u0648\u0633 \u06F1\u06F4\u06F0\u06F5',
    );
  });
}

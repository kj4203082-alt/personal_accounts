import '../../data/models/enums.dart';
import 'labels.dart';
import 'persian_digits.dart';
/// Number of decimal digits shown for a currency.
int decimalsOf(Currency c) => c.factor == 100 ? 2 : 0;
String _group(String digits) {
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}
/// Amount (smallest unit) as ASCII text with thousands separators,
/// e.g. 5000000 -> 5,000,000 and 125050 (usd) -> 1,250.50. No sign.
String formatAmountAscii(int amount, Currency c) {
  final abs = amount.abs();
  final decimals = decimalsOf(c);
  if (decimals == 0) return _group(abs.toString());
  final whole = abs ~/ c.factor;
  final frac = (abs % c.factor).toString().padLeft(decimals, '0');
  return '${_group(whole.toString())}.$frac';
}
/// Amount with Persian digits and a Persian decimal separator.
String formatAmount(int amount, Currency c) =>
    toPersianDigits(formatAmountAscii(amount, c)).replaceAll('.', '\u066B');
/// Amount with the currency name, e.g. 5,000,000 toman.
String formatMoney(int amount, Currency c) =>
    '${formatAmount(amount, c)} ${currencyName(c)}';
/// Balance with its label: positive is credit, negative is debt, zero has none.
String formatBalance(int balance, Currency c) {
  final money = formatMoney(balance, c);
  if (balance > 0) return '$money $creditLabel';
  if (balance < 0) return '${formatMoney(balance.abs(), c)} $debtLabel';
  return money;
}
/// Maximum accepted amount (smallest unit), to avoid unrealistic input.
const int maxAmount = 999999999999999;
/// Converts typed text to the smallest unit. Returns null if invalid.
/// Accepts Persian and Arabic digits, `,` and the Arabic thousands mark,
/// and `.` or the Arabic decimal mark. Rejects zero, negatives and
/// too many decimals.
int? parseAmount(String input, Currency c) {
  var s = input.trim();
  if (s.isEmpty) return null;
  final buffer = StringBuffer();
  for (final unit in s.codeUnits) {
    if (unit >= 0x06F0 && unit <= 0x06F9) {
      buffer.writeCharCode(unit - 0x06F0 + 0x30);
    } else if (unit >= 0x0660 && unit <= 0x0669) {
      buffer.writeCharCode(unit - 0x0660 + 0x30);
    } else if (unit == 0x066B) {
      buffer.write('.');
    } else if (unit == 0x066C || unit == 0x002C || unit == 0x0020) {
      continue; // thousands separators and spaces are ignored
    } else {
      buffer.writeCharCode(unit);
    }
  }
  s = buffer.toString();
  final match = RegExp(r'^(\d+)(?:\.(\d+))?$').firstMatch(s);
  if (match == null) return null;
  final whole = match.group(1)!;
  final frac = match.group(2) ?? '';
  final decimals = decimalsOf(c);
  if (frac.length > decimals) return null;
  final padded = frac.padRight(decimals, '0');
  final value = int.tryParse('$whole$padded');
  if (value == null || value <= 0 || value > maxAmount) return null;
  return value;
}

/// Converts ASCII digits 0-9 to Persian digits (U+06F0..U+06F9).
/// All other characters are left unchanged.
String toPersianDigits(String input) {
  final buffer = StringBuffer();
  for (final unit in input.codeUnits) {
    if (unit >= 0x30 && unit <= 0x39) {
      buffer.writeCharCode(unit - 0x30 + 0x06F0);
    } else {
      buffer.writeCharCode(unit);
    }
  }
  return buffer.toString();
}

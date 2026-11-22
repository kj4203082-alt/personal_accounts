import '../../data/models/enums.dart';
/// Display names of currencies (Dari), written with Unicode escapes.
String currencyName(Currency c) {
  switch (c) {
    case Currency.afn:
      return '\u0627\u0641\u063A\u0627\u0646\u06CC'; // afghani
    case Currency.irt:
      return '\u062A\u0648\u0645\u0627\u0646'; // toman
    case Currency.usd:
      return '\u062F\u0627\u0644\u0631'; // dollar
    case Currency.kaldar:
      return '\u06A9\u0644\u062F\u0627\u0631'; // kaldar
    case Currency.eur:
      return '\u06CC\u0648\u0631\u0648'; // euro
  }
}
/// Positive balance: the person has a credit.
const String creditLabel = '\u0637\u0644\u0628';
/// Negative balance: the person owes.
const String debtLabel = '\u0642\u0631\u0636\u062F\u0627\u0631';

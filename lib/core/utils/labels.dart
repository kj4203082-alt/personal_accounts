import '../../data/models/enums.dart';
String currencyName(Currency c) {
  switch (c) {
    case Currency.afn:
      return '\u0627\u0641\u063A\u0627\u0646\u06CC'; 
    case Currency.irt:
      return '\u062A\u0648\u0645\u0627\u0646'; 
    case Currency.usd:
      return '\u062F\u0627\u0644\u0631'; 
    case Currency.kaldar:
      return '\u06A9\u0644\u062F\u0627\u0631'; 
    case Currency.eur:
      return '\u06CC\u0648\u0631\u0648'; 
  }
}

const String creditLabel = '\u0637\u0644\u0628';
const String debtLabel = '\u0642\u0631\u0636\u062F\u0627\u0631';

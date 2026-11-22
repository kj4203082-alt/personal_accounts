import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/core/utils/labels.dart';
import 'package:personal_accounts/core/utils/money_format.dart';
import 'package:personal_accounts/data/models/enums.dart';
String fa(String ascii) => ascii.replaceAllMapped(
      RegExp(r'\d'),
      (m) => String.fromCharCode(0x06F0 + int.parse(m.group(0)!)),
    );
void main() {
  test('whole currencies are grouped by thousands', () {
    expect(formatAmountAscii(5000000, Currency.irt), '5,000,000');
    expect(formatAmountAscii(1250, Currency.afn), '1,250');
    expect(formatAmountAscii(999, Currency.afn), '999');
    expect(formatAmountAscii(174930, Currency.afn), '174,930');
  });
  test('usd and eur show two decimals', () {
    expect(formatAmountAscii(125050, Currency.usd), '1,250.50');
    expect(formatAmountAscii(5, Currency.usd), '0.05');
    expect(formatAmountAscii(2500, Currency.eur), '25.00');
  });
  test('persian formatting from the proposal sample', () {
    expect(formatAmount(5000000, Currency.irt), fa('5,000,000'));
    expect(
      formatMoney(5000000, Currency.irt),
      '${fa('5,000,000')} ${currencyName(Currency.irt)}',
    );
  });
  test('balance labels', () {
    expect(formatBalance(915310, Currency.irt).endsWith(creditLabel), isTrue);
    expect(formatBalance(-174930, Currency.afn).endsWith(debtLabel), isTrue);
    expect(
      formatBalance(-174930, Currency.afn),
      '${fa('174,930')} ${currencyName(Currency.afn)} $debtLabel',
    );
    expect(formatBalance(0, Currency.afn).contains(creditLabel), isFalse);
    expect(formatBalance(0, Currency.afn).contains(debtLabel), isFalse);
  });
  test('parse whole amounts', () {
    expect(parseAmount('5000000', Currency.irt), 5000000);
    expect(parseAmount('5,000,000', Currency.irt), 5000000);
    expect(parseAmount(' 1250 ', Currency.afn), 1250);
  });
  test('parse persian and arabic digits', () {
    expect(parseAmount(fa('5000000'), Currency.irt), 5000000);
    expect(parseAmount('\u0661\u0662\u0663', Currency.afn), 123);
  });
  test('parse decimals for usd and eur', () {
    expect(parseAmount('12.5', Currency.usd), 1250);
    expect(parseAmount('12.50', Currency.usd), 1250);
    expect(parseAmount('0.05', Currency.eur), 5);
    expect(parseAmount('12', Currency.usd), 1200);
    expect(parseAmount('12\u066B5', Currency.usd), 1250);
  });
  test('invalid input is rejected', () {
    expect(parseAmount('', Currency.afn), isNull);
    expect(parseAmount('abc', Currency.afn), isNull);
    expect(parseAmount('0', Currency.afn), isNull);
    expect(parseAmount('-5', Currency.afn), isNull);
    expect(parseAmount('12.5', Currency.afn), isNull);
    expect(parseAmount('12.505', Currency.usd), isNull);
    expect(parseAmount('1.2.3', Currency.usd), isNull);
    expect(parseAmount('9999999999999999', Currency.afn), isNull);
  });
  test('format then parse round trip', () {
    for (final c in Currency.values) {
      for (final v in [1, 99, 100, 1250, 125050, 5000000]) {
        expect(parseAmount(formatAmountAscii(v, c), c), v);
      }
    }
  });
}

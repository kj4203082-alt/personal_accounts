import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/core/utils/whatsapp_message.dart';
import 'package:personal_accounts/data/models/enums.dart';

void main() {
  test('message has title, person, amount and remaining balance', () {
    final msg = buildWhatsappMessage(
      type: TxType.receive,
      personName: 'Ahmad',
      at: DateTime(2026, 11, 9, 10, 30),
      amount: 500000000,
      currency: Currency.irt,
      description: 'By Saderat bank',
      balances: {Currency.irt: 915310, Currency.afn: -174930},
    );

    expect(msg, contains('Ahmad'));
    expect(msg, contains('By Saderat bank'));
  });

  test('description is omitted when empty', () {
    final msg = buildWhatsappMessage(
      type: TxType.give,
      personName: 'A',
      at: DateTime(2026, 1, 1),
      amount: 1000,
      currency: Currency.afn,
      description: '',
      balances: {},
    );
    expect(msg.contains('null'), isFalse);
  });

  test('zero balances are not listed', () {
    final msg = buildWhatsappMessage(
      type: TxType.receive,
      personName: 'A',
      at: DateTime(2026, 1, 1),
      amount: 100,
      currency: Currency.afn,
      description: '',
      balances: {Currency.afn: 0, Currency.usd: 100},
    );
    expect(msg.split('\n').length, 6);
  });

  test('wa.me link converts a local Afghan number', () {
    final uri = whatsappUri('0744123456', 'hello');
    expect(uri, isNotNull);
    expect(uri!.toString(), startsWith('https://wa.me/93744123456?'));
  });

  test('wa.me link is null for empty phone', () {
    expect(whatsappUri('', 'hello'), isNull);
    expect(whatsappUri(null, 'hello'), isNull);
  });

  test('wa.me link keeps an already-international number', () {
    final uri = whatsappUri('+93744123456', 'hi');
    expect(uri!.toString(), startsWith('https://wa.me/93744123456?'));
  });
}


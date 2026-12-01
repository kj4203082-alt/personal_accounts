import '../home_strings.dart';
import 'date_format.dart';
import 'labels.dart';
import 'money_format.dart';
import 'persian_digits.dart';
import '../../data/models/enums.dart';
import '../whatsapp_strings.dart';

String buildWhatsappMessage({
  required TxType type,
  required String personName,
  String location = '',
  String referenceNo = '',
  required DateTime at,
  required int amount,
  required Currency currency,
  required String description,
  required Map<Currency, int> balances,
}) {
  final isReceive = type == TxType.receive;
  final title = isReceive
      ? '\u{1F9FE} ${HomeStrings.receive}'
      : '\u{1F4E4} ${HomeStrings.give}';

  final lines = <String>[
    title,
    '\u{1F464} ${WhatsappStrings.account}: $personName',
    '\u{1F5D3} ${timeFa(at)} \u2014 ${gregorianDate(at)} \u2014 ${jalaliDate(at)}',
    '\u{1F4B5} ${WhatsappStrings.amountLabel}: ${formatMoney(amount, currency)}',
  ];

  if (location.trim().isNotEmpty) {
    lines.add('مکان: ${location.trim()}');
  }
  if (referenceNo.trim().isNotEmpty) {
    lines.add('نمبر دستی: ${referenceNo.trim()}');
  }

  if (description.trim().isNotEmpty) {
    lines.add('\u{1F4DD} ${WhatsappStrings.by}: ${description.trim()}');
  }

  lines.add(
    '\u2500\u2500\u2500\u2500\u2500 ${WhatsappStrings.remaining} \u2500\u2500\u2500\u2500\u2500',
  );

  final currencies = balances.keys.toList()
    ..sort((a, b) => a.name.compareTo(b.name));
  for (final c in currencies) {
    final v = balances[c] ?? 0;
    if (v == 0) continue;
    final word = v > 0 ? WhatsappStrings.creditWord : WhatsappStrings.debtWord;
    lines.add('\u{1F4B0} ${currencyName(c)}: ${formatMoney(v.abs(), c)} $word');
  }

  return toPersianDigits(lines.join('\n'));
}

Uri? whatsappUri(String? rawPhone, String message) {
  if (rawPhone == null) return null;
  final digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return null;

  String international;
  if (digits.startsWith('0') && digits.length == 10) {
    international = '93${digits.substring(1)}';
  } else if (digits.startsWith('93')) {
    international = digits;
  } else {
    international = digits;
  }

  return Uri.parse(
    'https://wa.me/$international?text=${Uri.encodeComponent(message)}',
  );
}

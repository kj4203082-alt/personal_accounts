import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/strings.dart';
import '../../core/utils/labels.dart';
import '../../core/utils/money_format.dart';
import '../../core/utils/persian_digits.dart';
import '../../data/database/app_database.dart';
import '../../data/models/enums.dart';
import '../../data/profile_repository.dart';
import 'pdf_kit.dart';

/// PDF of one person's account (hawala or khoraka): business header,
/// person and period, all entries, totals per currency and the final
/// balance. [periodStart]/[periodEnd] (end exclusive) are only shown.
Future<Uint8List> buildPersonReport({
  required String personName,
  /// The customer's saved location (shown in the info box when known).
  String? personLocation,
  required Section section,
  required List<LedgerEntry> entries,
  required Map<Currency, int> balances,
  required BusinessProfile profile,
  DateTime? periodStart,
  DateTime? periodEnd,
}) async {
  final theme = await loadPdfTheme();
  final logo = await loadLogo(profile.logoPath);
  final now = DateTime.now();
  final issuedAt = issuedAtText(now);
  final isHawala = section == Section.hawala;

  final sorted = entries.toList()
    ..sort((a, b) => a.occurredAt.compareTo(b.occurredAt));
  final active = sorted.where((e) => !e.voided).toList();

  // Totals per currency (voided entries are not counted).
  final received = <Currency, int>{};
  final given = <Currency, int>{};
  final commission = <Currency, int>{};
  for (final e in active) {
    final map = e.type == TxType.receive ? received : given;
    map[e.currency] = (map[e.currency] ?? 0) + e.amount;
    if (e.commission > 0) {
      commission[e.currency] = (commission[e.currency] ?? 0) + e.commission;
    }
  }
  final currencies = [
    for (final c in Currency.values)
      if (received.containsKey(c) ||
          given.containsKey(c) ||
          (balances[c] ?? 0) != 0)
        c,
  ];

  // Entries table.
  final columns = [
    const PdfColumn('#', flex: 0.45),
    const PdfColumn('تاریخ', flex: 1.25),
    const PdfColumn(Strings.docNo, flex: 0.85),
    PdfColumn(isHawala ? 'نمبر حواله' : 'نمبر خوراکه', flex: 0.85),
    PdfColumn(
      isHawala ? Strings.description : Strings.khorakaDescription,
      flex: 3,
      center: false,
    ),
    const PdfColumn(Strings.receive, flex: 1.35),
    const PdfColumn(Strings.give, flex: 1.35),
  ];
  final rows = <List<pw.Widget>>[];
  for (var i = 0; i < sorted.length; i++) {
    final e = sorted[i];
    final strike = e.voided;
    final money = formatMoney(e.amount, e.currency);
    final details = <String>[
      if (e.description.trim().isNotEmpty) e.description.trim(),
      if (e.location.trim().isNotEmpty) 'مکان: ${e.location.trim()}',
      if (e.commission > 0)
        '${Strings.commission}: ${formatMoney(e.commission, e.currency)}',
    ];
    rows.add([
      cellText(toPersianDigits('${i + 1}'), color: PdfPalette.textSecondary),
      cellDate(e.occurredAt, strike: strike),
      cellText(toPersianDigits(e.docNo.toString()), bold: true, strike: strike),
      cellText(
        e.referenceNo.trim().isEmpty
            ? '—'
            : toPersianDigits(e.referenceNo.trim()),
        strike: strike,
      ),
      pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          if (details.isEmpty)
            cellText('—', color: PdfPalette.textSecondary)
          else
            for (var d = 0; d < details.length; d++)
              cellText(
                details[d],
                align: pw.TextAlign.right,
                strike: strike,
                size: d == 0 ? 8.5 : 7.5,
                color: d == 0 ? null : PdfPalette.textSecondary,
              ),
          if (e.voided) voidTag(),
        ],
      ),
      e.type == TxType.receive
          ? cellText(money, color: PdfPalette.credit, bold: true, strike: strike)
          : cellText(''),
      e.type == TxType.give
          ? cellText(money, color: PdfPalette.debt, bold: true, strike: strike)
          : cellText(''),
    ]);
  }

  // Totals table.
  final totalColumns = [
    const PdfColumn(Strings.currency, flex: 1),
    const PdfColumn('مجموع رسید', flex: 1.5),
    const PdfColumn('مجموع برد', flex: 1.5),
    if (isHawala) const PdfColumn('مجموع کمیشن', flex: 1.3),
    const PdfColumn(Strings.balance, flex: 1.9),
  ];
  final totalRows = [
    for (final c in currencies)
      [
        cellText(currencyName(c), bold: true),
        cellText(
          formatAmount(received[c] ?? 0, c),
          color: PdfPalette.credit,
          bold: true,
        ),
        cellText(
          formatAmount(given[c] ?? 0, c),
          color: PdfPalette.debt,
          bold: true,
        ),
        if (isHawala)
          cellText(
            formatAmount(commission[c] ?? 0, c),
            color: PdfPalette.textSecondary,
          ),
        _balanceCell(balances[c] ?? 0, c),
      ],
  ];

  final doc = pw.Document(
    theme: theme,
    title: '$personName - ${isHawala ? Strings.hawala : Strings.khoraka}',
    author: profile.name,
  );
  doc.addPage(
    pw.MultiPage(
      textDirection: pw.TextDirection.rtl,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(28, 28, 28, 22),
      footer: (context) => pdfFooter(context, issuedAt),
      build: (context) => [
        pdfHeaderBand(
          title: isHawala ? 'صورت حساب حواله‌جات' : 'صورت حساب خوراکه',
          subtitle: 'تاریخ گزارش: $issuedAt',
          businessName: profile.name,
          phone: profile.phone,
          logo: logo,
        ),
        pw.SizedBox(height: 12),
        pdfInfoBox([
          ('نام شخص', personName),
          if (personLocation != null && personLocation.trim().isNotEmpty)
            ('مکان', personLocation.trim()),
          if (periodStart != null && periodEnd != null)
            ('دوره', periodText(periodStart, periodEnd)),
          ('تعداد معاملات', toPersianDigits(active.length.toString())),
          if (sorted.length != active.length)
            ('باطل شده', toPersianDigits('${sorted.length - active.length}')),
        ]),
        pdfSectionTitle('جزئیات معاملات'),
        if (rows.isEmpty)
          pw.Padding(
            padding: const pw.EdgeInsets.all(16),
            child: pw.Center(
              child: cellText(
                Strings.noHistory,
                color: PdfPalette.textSecondary,
                size: 10,
              ),
            ),
          )
        else
          pdfTable(columns: columns, rows: rows),
        // Inseparable keeps the summary title, table and final balance
        // together on one page (Column and Container can span pages).
        pw.Inseparable(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              if (currencies.isNotEmpty) ...[
                pdfSectionTitle('خلاصهٔ حساب'),
                pdfTable(columns: totalColumns, rows: totalRows),
              ],
              pw.SizedBox(height: 12),
              _finalBalance(balances, currencies),
            ],
          ),
        ),
      ],
    ),
  );
  return doc.save();
}

/// Balance with طلب (green) or قرضدار (red).
pw.Widget _balanceCell(int value, Currency c) {
  if (value == 0) {
    return cellText(Strings.zeroBalance, color: PdfPalette.textSecondary);
  }
  return cellText(
    formatBalance(value, c),
    bold: true,
    color: value > 0 ? PdfPalette.credit : PdfPalette.debt,
  );
}

/// Highlighted box with the final balance of every currency.
pw.Widget _finalBalance(Map<Currency, int> balances, List<Currency> currencies) {
  final nonZero = [
    for (final c in currencies)
      if ((balances[c] ?? 0) != 0) c,
  ];
  return pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: pw.BoxDecoration(
      color: PdfPalette.brandTint,
      border: pw.Border.all(color: PdfPalette.brand, width: 1),
      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(10)),
    ),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: pw.Text(
            'بیلانس نهایی',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: PdfPalette.brandDark,
            ),
          ),
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            if (nonZero.isEmpty)
              cellText(Strings.zeroBalance, size: 11, bold: true)
            else
              for (final c in nonZero)
                pw.Text(
                  formatBalance(balances[c]!, c),
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                    color: balances[c]! > 0
                        ? PdfPalette.credit
                        : PdfPalette.debt,
                  ),
                ),
          ],
        ),
      ],
    ),
  );
}

import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/utils/money_format.dart';
import '../../core/utils/persian_digits.dart';
import '../../data/card_repository.dart';
import '../../data/models/enums.dart';
import '../../data/profile_repository.dart';
import 'pdf_kit.dart';

/// PDF of card-reader (cash-out) entries of one group in a period:
/// header, summary, the full table (amount red, remaining green).
/// [periodEnd] is exclusive.
Future<Uint8List> buildCardReport({
  required List<CardEntryRow> rows,
  required int groupId,
  required DateTime periodStart,
  required DateTime periodEnd,
  BusinessProfile? profile,
}) async {
  final theme = await loadPdfTheme();
  final logo = await loadLogo(profile?.logoPath);
  final issuedAt = issuedAtText(DateTime.now());
  final groupName = groupId == 1 ? 'بخش اول' : 'بخش دوم';

  final sorted = rows.toList()
    ..sort((a, b) {
      final t = a.entry.occurredAt.compareTo(b.entry.occurredAt);
      return t != 0 ? t : a.entry.id.compareTo(b.entry.id);
    });
  final active = sorted.where((r) => !r.entry.voided).toList();
  final periodTotal = active.fold<int>(0, (s, r) => s + r.entry.amount);
  final lastRemaining = sorted.isEmpty ? 0 : sorted.last.runningTotal;
  const afn = Currency.afn;

  const columns = [
    PdfColumn('#', flex: 0.4),
    PdfColumn('شماره سند', flex: 0.75),
    PdfColumn('تاریخ', flex: 1.05),
    PdfColumn('شماره کارت', flex: 1.5),
    PdfColumn('نام دارنده کارت', flex: 1.3),
    PdfColumn('نام پدر', flex: 1),
    PdfColumn('مکان و آدرس', flex: 1.3, center: false),
    PdfColumn('توضیحات', flex: 1.6, center: false),
    PdfColumn('مبلغ', flex: 1.2),
    PdfColumn('باقیمانده', flex: 1.3),
  ];
  final tableRows = <List<pw.Widget>>[];
  for (var i = 0; i < sorted.length; i++) {
    final row = sorted[i];
    final e = row.entry;
    final strike = e.voided;
    String orDash(String s) => s.trim().isEmpty ? '—' : s.trim();
    tableRows.add([
      cellText(toPersianDigits('${i + 1}'), color: PdfPalette.textSecondary),
      cellText(toPersianDigits(e.docNo.toString()), bold: true, strike: strike),
      cellDate(e.occurredAt, strike: strike),
      cellText(toPersianDigits(e.cardNo), strike: strike),
      pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          cellText(e.holderName, bold: true, strike: strike),
          if (e.voided) voidTag(neutral: true),
        ],
      ),
      cellText(orDash(e.fatherName), strike: strike),
      cellText(
        orDash(e.location),
        align: pw.TextAlign.right,
        strike: strike,
      ),
      cellText(
        orDash(e.description),
        align: pw.TextAlign.right,
        strike: strike,
      ),
      cellText(
        formatMoney(e.amount, afn),
        color: PdfPalette.text,
        bold: true,
        strike: strike,
      ),
      cellText(
        formatMoney(row.runningTotal, afn),
        color: PdfPalette.credit,
        bold: true,
      ),
    ]);
  }

  final doc = pw.Document(
    theme: theme,
    title: 'کارت‌خوان - $groupName',
    author: profile?.name,
  );
  doc.addPage(
    pw.MultiPage(
      textDirection: pw.TextDirection.rtl,
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.fromLTRB(24, 24, 24, 18),
      footer: (context) => pdfFooter(context, issuedAt),
      build: (context) => [
        pdfHeaderBand(
          title: 'گزارش کارت‌خوان — $groupName',
          subtitle: 'تاریخ گزارش: $issuedAt',
          businessName: profile?.name,
          phone: profile?.phone,
          logo: logo,
        ),
        pw.SizedBox(height: 12),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pdfInfoBox([
                ('دوره', periodText(periodStart, periodEnd)),
                ('تعداد ثبت‌ها', toPersianDigits(active.length.toString())),
                if (sorted.length != active.length)
                  (
                    'باطل شده',
                    toPersianDigits('${sorted.length - active.length}'),
                  ),
              ]),
            ),
            pw.SizedBox(width: 10),
            _amountBox('مجموع کیش‌اوت این دوره', formatMoney(periodTotal, afn),
                PdfPalette.brand, PdfPalette.brandTint),
            pw.SizedBox(width: 10),
            _amountBox('باقیمانده (آخر دوره)', formatMoney(lastRemaining, afn),
                PdfPalette.credit, PdfPalette.creditTint),
          ],
        ),
        pdfSectionTitle('لیست معاملات'),
        pdfTable(columns: columns, rows: tableRows),
      ],
    ),
  );
  return doc.save();
}

pw.Widget _amountBox(String label, String value, PdfColor color, PdfColor tint) {
  return pw.Container(
    width: 150,
    padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    decoration: pw.BoxDecoration(
      color: tint,
      border: pw.Border.all(color: color, width: 0.8),
      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          pdfSafe(label),
          style: pw.TextStyle(fontSize: 8, color: color),
        ),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 12.5,
            fontWeight: pw.FontWeight.bold,
            color: color,
          ),
        ),
      ],
    ),
  );
}

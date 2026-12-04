import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/utils/date_format.dart';
import '../../core/utils/persian_digits.dart';

/// Shared look of every PDF (hawala, khoraka, card reader), matching the
/// app's design system: emerald header, clean tables, green/red amounts.
class PdfPalette {
  PdfPalette._();
  static const brand = PdfColor.fromInt(0xFF0B6E4F);
  static const brandDark = PdfColor.fromInt(0xFF064E38);
  static const brandTint = PdfColor.fromInt(0xFFE3F3EC);
  static const credit = PdfColor.fromInt(0xFF15803D);
  static const creditTint = PdfColor.fromInt(0xFFE6F4EA);
  static const debt = PdfColor.fromInt(0xFFD32F2F);
  static const debtTint = PdfColor.fromInt(0xFFFDECEC);
  static const text = PdfColor.fromInt(0xFF15211C);
  static const textSecondary = PdfColor.fromInt(0xFF5E6E67);
  static const line = PdfColor.fromInt(0xFFDCE3E0);
  /// Table grid lines: darker than [line] so every cell is clearly boxed.
  static const grid = PdfColor.fromInt(0xFFA9B8B1);
  static const zebra = PdfColor.fromInt(0xFFF6F8F7);
}

/// Vazirmatn regular + bold, so Dari text renders correctly.
Future<pw.ThemeData> loadPdfTheme() async {
  final regular = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Vazirmatn-Regular.ttf'),
  );
  final bold = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Vazirmatn-Bold.ttf'),
  );
  return pw.ThemeData.withFont(base: regular, bold: bold).copyWith(
        defaultTextStyle: pw.TextStyle(
          font: regular,
          fontBold: bold,
          fontSize: 9,
          color: PdfPalette.text,
        ),
      );
}

/// Logo file as a PDF image, or null when missing.
Future<pw.ImageProvider?> loadLogo(String? path) async {
  if (path == null) return null;
  final file = File(path);
  if (!await file.exists()) return null;
  return pw.MemoryImage(await file.readAsBytes());
}

/// "۱۴۰۵/۰۹/۱۰  ۱۳:۱۲" for the moment the report is made.
String issuedAtText(DateTime now) => '${jalaliDate(now)}  ${timeFa(now)}';

/// Report period as text; [end] is exclusive (start of the next day).
String periodText(DateTime start, DateTime end) {
  final last = end.subtract(const Duration(days: 1));
  return '${jalaliDate(start)}  تا  ${jalaliDate(last)}';
}

/// Emerald band at the top of the first page: logo, business name and
/// phone on one side; report title and issue date on the other.
pw.Widget pdfHeaderBand({
  required String title,
  required String subtitle,
  String? businessName,
  String? phone,
  pw.ImageProvider? logo,
}) {
  final hasName = businessName != null && businessName.trim().isNotEmpty;
  final hasPhone = phone != null && phone.trim().isNotEmpty;
  return pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 18, vertical: 14),
    decoration: const pw.BoxDecoration(
      color: PdfPalette.brand,
      borderRadius: pw.BorderRadius.all(pw.Radius.circular(10)),
    ),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        // Logo (or a white mark when there is none).
        pw.Container(
          width: 46,
          height: 46,
          decoration: const pw.BoxDecoration(
            color: PdfColors.white,
            shape: pw.BoxShape.circle,
          ),
          alignment: pw.Alignment.center,
          child: logo != null
              ? pw.ClipOval(
                  child: pw.Image(logo, width: 46, height: 46, fit: pw.BoxFit.cover),
                )
              : pw.Text(
                  hasName ? businessName.trim().substring(0, 1) : 'ح',
                  style: pw.TextStyle(
                    color: PdfPalette.brand,
                    fontSize: 20,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
        ),
        pw.SizedBox(width: 12),
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                pdfSafe(hasName ? businessName.trim() : 'حساب و کتاب'),
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 15,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              if (hasPhone)
                pw.Text(
                  toPersianDigits(phone.trim()),
                  style: const pw.TextStyle(
                    color: PdfPalette.brandTint,
                    fontSize: 9.5,
                  ),
                ),
            ],
          ),
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Text(
              pdfSafe(title),
              style: pw.TextStyle(
                color: PdfColors.white,
                fontSize: 14,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              pdfSafe(subtitle),
              style: const pw.TextStyle(
                color: PdfPalette.brandTint,
                fontSize: 9,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

/// Light box with label/value pairs (person, period, counts...).
pw.Widget pdfInfoBox(List<(String, String)> items) {
  return pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: pw.BoxDecoration(
      color: PdfPalette.zebra,
      border: pw.Border.all(color: PdfPalette.line, width: 0.8),
      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
    ),
    child: pw.Wrap(
      spacing: 26,
      runSpacing: 6,
      children: [
        for (final (label, value) in items)
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                pdfSafe(label),
                style: const pw.TextStyle(
                  fontSize: 8,
                  color: PdfPalette.textSecondary,
                ),
              ),
              pw.Text(
                pdfSafe(value),
                style: pw.TextStyle(
                  fontSize: 10.5,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
      ],
    ),
  );
}

/// Bold section title with a short emerald bar.
pw.Widget pdfSectionTitle(String text) {
  return pw.Padding(
    padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
    child: pw.Row(
      children: [
        pw.Container(
          width: 4,
          height: 13,
          decoration: const pw.BoxDecoration(
            color: PdfPalette.brand,
            borderRadius: pw.BorderRadius.all(pw.Radius.circular(2)),
          ),
        ),
        pw.SizedBox(width: 6),
        pw.Text(
          pdfSafe(text),
          style: pw.TextStyle(fontSize: 11.5, fontWeight: pw.FontWeight.bold),
        ),
      ],
    ),
  );
}

/// One table column: title, relative width and alignment.
class PdfColumn {
  const PdfColumn(this.title, {this.flex = 1, this.center = true});
  final String title;
  final double flex;
  final bool center;
}

/// Table with an emerald header, zebra rows and thin lines.
///
/// [columns] and each row of [rows] are given in reading order (right to
/// left); they are reversed here because pdf tables are laid out left to
/// right. The header repeats on every page.
pw.Widget pdfTable({
  required List<PdfColumn> columns,
  required List<List<pw.Widget>> rows,
}) {
  final cols = columns.reversed.toList();
  pw.Widget headerCell(PdfColumn c) => pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 7),
        alignment: pw.Alignment.center,
        child: pw.Text(
          pdfSafe(c.title),
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(
            color: PdfColors.white,
            fontWeight: pw.FontWeight.bold,
            fontSize: 8.5,
          ),
        ),
      );
  pw.Widget bodyCell(PdfColumn c, pw.Widget child) => pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
        alignment:
            c.center ? pw.Alignment.center : pw.Alignment.centerRight,
        child: child,
      );

  return pw.Table(
    columnWidths: {
      for (var i = 0; i < cols.length; i++)
        i: pw.FlexColumnWidth(cols[i].flex),
    },
    // Full grid: every cell is boxed so neighbouring columns (e.g. رسید and
    // برد) never run into each other.
    border: const pw.TableBorder(
      left: pw.BorderSide(color: PdfPalette.grid, width: 0.8),
      right: pw.BorderSide(color: PdfPalette.grid, width: 0.8),
      top: pw.BorderSide(color: PdfPalette.grid, width: 0.8),
      bottom: pw.BorderSide(color: PdfPalette.grid, width: 0.8),
      horizontalInside: pw.BorderSide(color: PdfPalette.grid, width: 0.6),
      verticalInside: pw.BorderSide(color: PdfPalette.grid, width: 0.6),
    ),
    defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
    children: [
      pw.TableRow(
        repeat: true,
        decoration: const pw.BoxDecoration(color: PdfPalette.brand),
        children: [for (final c in cols) headerCell(c)],
      ),
      for (var r = 0; r < rows.length; r++)
        pw.TableRow(
          decoration: pw.BoxDecoration(
            color: r.isOdd ? PdfPalette.zebra : PdfColors.white,
          ),
          children: [
            for (var i = 0; i < cols.length; i++)
              bodyCell(cols[i], rows[r][cols.length - 1 - i]),
          ],
        ),
    ],
  );
}

/// Plain cell text; [muted] for secondary info, [strike] for voided rows.
pw.Widget cellText(
  String text, {
  PdfColor? color,
  bool bold = false,
  bool strike = false,
  double size = 8.5,
  pw.TextAlign align = pw.TextAlign.center,
}) {
  return pw.Text(
    pdfSafe(text),
    textAlign: align,
    style: pw.TextStyle(
      fontSize: size,
      color: color,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      decoration: strike ? pw.TextDecoration.lineThrough : null,
    ),
  );
}

/// Shamsi date and time with the Gregorian date under it, in a table cell.
pw.Widget cellDate(DateTime t, {bool strike = false}) {
  return pw.Column(
    mainAxisSize: pw.MainAxisSize.min,
    children: [
      cellText(jalaliDate(t), strike: strike),
      cellText(timeFa(t), size: 7.5, strike: strike),
      cellText(
        gregorianDate(t),
        size: 7,
        color: PdfPalette.textSecondary,
        strike: strike,
      ),
    ],
  );
}

/// Small «باطل» tag for voided rows: red in hawala/khoraka, grey when
/// [neutral] (card reader, which uses no red).
pw.Widget voidTag({bool neutral = false}) => pw.Container(
      margin: const pw.EdgeInsets.only(top: 2),
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: pw.BoxDecoration(
        color: neutral ? PdfPalette.zebra : PdfPalette.debtTint,
        border: neutral
            ? pw.Border.all(color: PdfPalette.grid, width: 0.6)
            : null,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      child: pw.Text(
        'باطل',
        style: pw.TextStyle(
          fontSize: 7,
          color: neutral ? PdfPalette.textSecondary : PdfPalette.debt,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );

/// Footer of every page: app name, issue time and page numbers.
pw.Widget pdfFooter(pw.Context context, String issuedAt) {
  return pw.Container(
    margin: const pw.EdgeInsets.only(top: 10),
    padding: const pw.EdgeInsets.only(top: 6),
    decoration: const pw.BoxDecoration(
      border: pw.Border(top: pw.BorderSide(color: PdfPalette.line, width: 0.8)),
    ),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          'حساب و کتاب  •  تاریخ چاپ: $issuedAt',
          style: const pw.TextStyle(
            fontSize: 7.5,
            color: PdfPalette.textSecondary,
          ),
        ),
        pw.Text(
          'صفحه ${toPersianDigits(context.pageNumber.toString())} از '
          '${toPersianDigits(context.pagesCount.toString())}',
          style: const pw.TextStyle(
            fontSize: 7.5,
            color: PdfPalette.textSecondary,
          ),
        ),
      ],
    ),
  );
}

/// The pdf package draws the zero-width non-joiner (نیم‌فاصله) as a broken
/// glyph (e.g. «حواله‌جات» shows as «حوالهٔجات»), so it is replaced with a
/// normal space in every PDF text.
String pdfSafe(String text) => text.replaceAll('‌', ' ');

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/home_strings.dart';
import '../../core/strings.dart';
import '../../core/utils/date_format.dart';
import '../../core/utils/labels.dart';
import '../../core/utils/money_format.dart';
import '../../core/utils/persian_digits.dart';
import '../../data/database/app_database.dart';
import '../../data/models/enums.dart';
import '../../data/profile_repository.dart';

/// Builds the PDF report of one person's full ledger, matching the
/// proposal's sample report: name, phone and logo at the top, date, doc
/// no, description, receive/give per currency, and the final balance.
Future<Uint8List> buildPersonReport({
  required String personName,
  required Section section,
  required List<LedgerEntry> entries,
  required Map<Currency, int> balances,
  required BusinessProfile profile,
}) async {
  final regularData =
      await rootBundle.load('assets/fonts/Vazirmatn-Regular.ttf');
  final boldData = await rootBundle.load('assets/fonts/Vazirmatn-Bold.ttf');
  final regular = pw.Font.ttf(regularData);
  final bold = pw.Font.ttf(boldData);
  final theme = pw.ThemeData.withFont(base: regular, bold: bold);

  pw.ImageProvider? logo;
  if (profile.logoPath != null) {
    final file = File(profile.logoPath!);
    if (await file.exists()) {
      logo = pw.MemoryImage(await file.readAsBytes());
    }
  }

  final doc = pw.Document(theme: theme);
  final sectionTitle =
      section == Section.hawala ? HomeStrings.hawala : HomeStrings.khoraka;

  final sorted = entries.toList()
    ..sort((a, b) => a.occurredAt.compareTo(b.occurredAt));

  final headers = [
    Strings.docNo,
    'تاریخ',
    Strings.description,
    Strings.receive,
    Strings.give,
  ];

  final rows = <List<String>>[];
  for (final e in sorted) {
    final doc = toPersianDigits(e.docNo.toString());
    final date = '${jalaliDate(e.occurredAt)}\n${gregorianDate(e.occurredAt)}';
    var desc = e.description;
    if (e.commission > 0) {
      desc = '$desc  (${Strings.commission}: ${formatMoney(e.commission, e.currency)})';
    }
    if (e.voided) {
      desc = '$desc  [${HomeStrings.voided}]';
    }
    final receive =
        e.type == TxType.receive ? formatMoney(e.amount, e.currency) : '';
    final give =
        e.type == TxType.give ? formatMoney(e.amount, e.currency) : '';
    rows.add([doc, date, desc, receive, give]);
  }

  final balanceLines = <String>[
    for (final c in Currency.values)
      if ((balances[c] ?? 0) != 0)
        '${currencyName(c)}: ${formatBalance(balances[c]!, c)}',
  ];

  doc.addPage(
    pw.MultiPage(
      textDirection: pw.TextDirection.rtl,
      pageFormat: PdfPageFormat.a4,
      header: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    (profile.name != null && profile.name!.isNotEmpty)
                        ? profile.name!
                        : sectionTitle,
                    style: pw.TextStyle(
                        fontSize: 16, fontWeight: pw.FontWeight.bold),
                  ),
                  if (profile.phone != null && profile.phone!.isNotEmpty)
                    pw.Text(profile.phone!, style: const pw.TextStyle(fontSize: 10)),
                ],
              ),
              if (logo != null) pw.Image(logo, width: 48, height: 48),
            ],
          ),
          pw.Divider(),
          pw.Text(
            sectionTitle,
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(personName, style: const pw.TextStyle(fontSize: 12)),
          pw.SizedBox(height: 8),
        ],
      ),
      build: (context) => [
        if (rows.isEmpty)
          pw.Text(Strings.noHistory)
        else
          pw.TableHelper.fromTextArray(
            headers: headers,
            data: rows,
            headerDecoration:
                const pw.BoxDecoration(color: PdfColors.grey300),
            cellAlignment: pw.Alignment.center,
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            headerStyle:
                pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
            cellStyle: const pw.TextStyle(fontSize: 9),
          ),
        pw.SizedBox(height: 16),
        pw.Container(
          alignment: pw.AlignmentDirectional.centerEnd,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                Strings.balance,
                style:
                    pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11),
              ),
              if (balanceLines.isEmpty)
                pw.Text(Strings.zeroBalance)
              else
                for (final line in balanceLines)
                  pw.Text(line, style: const pw.TextStyle(fontSize: 11)),
            ],
          ),
        ),
      ],
    ),
  );

  return doc.save();
}
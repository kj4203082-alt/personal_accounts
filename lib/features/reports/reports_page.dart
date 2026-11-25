import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});

  Future<void> _testPdf() async {
    final regularData =
        await rootBundle.load('assets/fonts/Vazirmatn-Regular.ttf');
    final boldData =
        await rootBundle.load('assets/fonts/Vazirmatn-Bold.ttf');
    final regular = pw.Font.ttf(regularData);
    final bold = pw.Font.ttf(boldData);

    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
    );
    doc.addPage(
      pw.Page(
        textDirection: pw.TextDirection.rtl,
        build: (context) => pw.Center(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Text(
                'این یک آزمایش گزارش است',
                style: const pw.TextStyle(fontSize: 24),
              ),
              pw.SizedBox(height: 12),
              pw.Text(
                'مبلغ: ۵,۰۰۰,۰۰۰ تومان — تاریخ: ۱۴۰۵/۰۸/۱۸',
                style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
              ),
            ],
          ),
        ),
      ),
    );

    await Printing.layoutPdf(onLayout: (format) => doc.save());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('گزارش‌ها')),
      body: Center(
        child: FilledButton(
          onPressed: _testPdf,
          child: const Text('آزمایش PDF'),
        ),
      ),
    );
  }
}
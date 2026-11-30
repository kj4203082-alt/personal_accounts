import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:flutter/services.dart' show rootBundle;
import 'package:printing/printing.dart';
import '../../core/card_strings.dart';
import '../../core/utils/date_format.dart';
import '../../core/utils/money_format.dart';
import '../../core/utils/persian_digits.dart';
import '../../data/card_repository.dart';
import '../../data/models/enums.dart';
import '../../data/providers.dart';
class CardListPage extends ConsumerWidget {
  const CardListPage({super.key, this.groupId = 1});
  final int groupId;
  Future<void> _exportPdf(
    BuildContext context,
    List<CardEntryRow> entries,
  ) async {
    try {
      final regularData =
          await rootBundle.load('assets/fonts/Vazirmatn-Regular.ttf');
      final boldData =
          await rootBundle.load('assets/fonts/Vazirmatn-Bold.ttf');
      final regular = pw.Font.ttf(regularData);
      final bold = pw.Font.ttf(boldData);
      final pdf = pw.Document(
        theme: pw.ThemeData.withFont(base: regular, bold: bold),
      );
      final rows = entries.map((row) {
        final e = row.entry;
        return [
          toPersianDigits(e.docNo.toString()),
          toPersianDigits(e.cardNo),
          e.holderName,
          e.fatherName,
          e.location,
          formatMoney(e.amount, Currency.afn),
          '${jalaliDate(e.occurredAt)}\n${gregorianDate(e.occurredAt)}',
          e.description,
          formatMoney(row.runningTotal, Currency.afn),
        ];
      }).toList();
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4.landscape,
          textDirection: pw.TextDirection.rtl,
          margin: const pw.EdgeInsets.all(20),
          build: (context) => [
            pw.Center(
              child: pw.Text(
                'لیست معاملات کارت‌خوان',
                style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
              ),
            ),
            pw.SizedBox(height: 15),
            pw.TableHelper.fromTextArray(
              headers: [
                'شماره سند',
                'شماره کارت',
                'نام دارنده کارت',
                'نام پدر',
                'مکان و آدرس',
                'مبلغ',
                'تاریخ',
                'توضیحات',
                'باقیمانده',
              ],
              data: rows,
              headerDecoration:
                  const pw.BoxDecoration(color: PdfColors.grey300),
              headerStyle:
                  pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
              cellStyle: const pw.TextStyle(fontSize: 8),
              cellAlignment: pw.Alignment.center,
              border: pw.TableBorder.all(
                color: PdfColors.grey600,
                width: 0.5,
              ),
            ),
          ],
        ),
      );
      await Printing.sharePdf(
        bytes: await pdf.save(),
        filename: 'card_reader_group_${groupId}.pdf',
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطا در ساخت PDF: $e')),
        );
      }
    }
  }
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(cardEntriesProvider(groupId));
    return Scaffold(
      appBar: AppBar(
        title: Text(groupId == 1 ? 'ثبت‌های بخش اول' : 'ثبت‌های بخش دوم'),
        actions: [
          entries.when(
            data: (list) => IconButton(
              tooltip: 'خروجی PDF',
              icon: const Icon(Icons.picture_as_pdf),
              onPressed: list.isEmpty
                  ? null
                  : () => _exportPdf(context, list),
            ),
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
          ),
        ],
      ),
      body: entries.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) {
          if (list.isEmpty) {
            return Center(
              child: Text(
                CardStrings.noEntries,
                textAlign: TextAlign.center,
              ),
            );
          }
          final total = list.first.runningTotal;
          return Directionality(
            textDirection: TextDirection.rtl,
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 90),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowColor: WidgetStateProperty.all(
                          Theme.of(context).colorScheme.surfaceContainerHighest,
                        ),
                        border: TableBorder.all(
                          color: Theme.of(context).dividerColor,
                          width: 0.5,
                        ),
                        columnSpacing: 18,
                        columns: const [
                          DataColumn(label: Text('شماره سند')),
                          DataColumn(label: Text('شماره کارت')),
                          DataColumn(label: Text('نام دارنده کارت')),
                          DataColumn(label: Text('نام پدر')),
                          DataColumn(label: Text('مکان و آدرس')),
                          DataColumn(label: Text('مبلغ')),
                          DataColumn(label: Text('تاریخ')),
                          DataColumn(label: Text('توضیحات')),
                          DataColumn(label: Text('باقیمانده')),
                          DataColumn(label: Text('وضعیت')),
                          DataColumn(label: Text('عملیات')),
                        ],
                        rows: list.map((row) {
                          final e = row.entry;
                          return DataRow(
                            cells: [
                              DataCell(Text(toPersianDigits(e.docNo.toString()))),
                              DataCell(Text(toPersianDigits(e.cardNo))),
                              DataCell(Text(e.holderName)),
                              DataCell(Text(e.fatherName)),
                              DataCell(Text(e.location)),
                              DataCell(Text(formatMoney(e.amount, Currency.afn))),
                              DataCell(
                                Text(
                                  '${jalaliDate(e.occurredAt)}\n${gregorianDate(e.occurredAt)}',
                                ),
                              ),
                              DataCell(Text(e.description)),
                              DataCell(
                                Text(formatMoney(row.runningTotal, Currency.afn)),
                              ),
                              DataCell(
                                Text(e.voided ? 'باطل شده' : 'فعال'),
                              ),
                              DataCell(
                                e.voided
                                    ? const SizedBox.shrink()
                                    : IconButton(
                                        tooltip: 'ویرایش ثبت',
                                        icon: const Icon(Icons.edit),
                                        onPressed: () => context.push(
                                          '/cardreader/entry',
                                          extra: e,
                                        ),
                                      ),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ),
                Card(
                  margin: const EdgeInsets.fromLTRB(12, 12, 12, 80),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'مجموع کیش‌اوت',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          formatMoney(total, Currency.afn),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/cardreader/entry?groupId=${groupId}'),
        icon: const Icon(Icons.add),
        label: const Text(CardStrings.newEntry),
      ),
    );
  }
}





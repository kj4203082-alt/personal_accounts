import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../core/utils/date_format.dart';
import '../../data/ledger_repository.dart';
import '../../data/models/enums.dart';
import '../../data/providers.dart';
import 'person_report.dart';

/// Builds the PDF of one person's full account.
Future<Uint8List> _buildReport(
  WidgetRef ref,
  Section section,
  PersonSummary summary,
) async {
  final entries = await ref
      .read(ledgerRepositoryProvider)
      .watchEntriesOf(summary.person.id)
      .first;
  final profile = await ref.read(profileRepositoryProvider).getProfile(section);
  return buildPersonReport(
    personName: summary.person.name,
    section: section,
    entries: entries,
    balances: summary.balances,
    profile: profile,
  );
}

/// File name like "Ahmad_1405-09-06.pdf" (characters that are not allowed
/// in file names are removed).
String reportFileName(String personName, DateTime now) {
  final safe = personName
      .replaceAll(RegExp(r'[\\/:*?"<>|]'), '')
      .replaceAll(RegExp(r'\s+'), '_');
  final date = jalaliDateAscii(now).replaceAll('/', '-');
  return '${safe.isEmpty ? 'report' : safe}_$date.pdf';
}

/// Opens the Android share sheet with the PDF, so it can be sent on
/// WhatsApp (or saved). Shows a progress dialog while the PDF is built.
Future<void> sharePersonReport(
  BuildContext context,
  WidgetRef ref,
  Section section,
  PersonSummary summary,
) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const Center(child: CircularProgressIndicator()),
  );
  try {
    final bytes = await _buildReport(ref, section, summary);
    navigator.pop();
    await Printing.sharePdf(
      bytes: bytes,
      filename: reportFileName(summary.person.name, DateTime.now()),
    );
  } catch (e) {
    navigator.pop();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطا در ساختن گزارش: $e')),
      );
    }
  }
}

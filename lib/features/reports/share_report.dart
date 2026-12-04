import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../core/utils/date_format.dart';
import '../../core/utils/date_range_dialog.dart';
import '../../data/ledger_repository.dart';
import '../../data/models/balance.dart';
import '../../data/models/enums.dart';
import '../../data/providers.dart';
import 'person_report.dart';

Future<Uint8List> _buildReport(
  WidgetRef ref,
  Section section,
  PersonSummary summary,
  DateTimeRange range,
) async {
  final entries = await ref
      .read(ledgerRepositoryProvider)
      .watchEntriesOf(summary.person.id)
      .first;
  final filtered = entries
      .where(
        (e) =>
            !e.occurredAt.isBefore(range.start) &&
            e.occurredAt.isBefore(range.end),
      )
      .toList();
  final balances = computeBalances(
    filtered.map(
      (e) => (
        type: e.type,
        currency: e.currency,
        amount: e.amount,
        commission: e.commission,
        voided: e.voided,
      ),
    ),
  );
  final profile = await ref.read(profileRepositoryProvider).getProfile(section);
  final location = await ref
      .read(ledgerRepositoryProvider)
      .savedLocation(summary.person.id);
  return buildPersonReport(
    personName: summary.person.name,
    personLocation: location,
    section: section,
    entries: filtered,
    balances: balances,
    profile: profile,
    periodStart: range.start,
    periodEnd: range.end,
  );
}

String reportFileName(String personName, DateTime now) {
  final safe = personName
      .replaceAll(RegExp(r'[\\/:*?"<>|]'), '')
      .replaceAll(RegExp(r'\s+'), '_');
  final date = jalaliDateAscii(now).replaceAll('/', '-');
  final prefix = safe.isEmpty ? 'report' : safe;
  return '${prefix}_$date.pdf';
}

Future<void> sharePersonReport(
  BuildContext context,
  WidgetRef ref,
  Section section,
  PersonSummary summary,
) async {
  final range = await showJalaliDateRangeDialog(context);
  if (range == null || !context.mounted) return;
  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const Center(child: CircularProgressIndicator()),
  );
  try {
    final bytes = await _buildReport(ref, section, summary, range);
    navigator.pop();
    await Printing.sharePdf(
      bytes: bytes,
      filename: reportFileName(summary.person.name, DateTime.now()),
    );
  } catch (e) {
    navigator.pop();
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('خطا در ساختن گزارش: $e')));
    }
  }
}

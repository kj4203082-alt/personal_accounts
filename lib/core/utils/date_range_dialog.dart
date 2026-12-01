import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shamsi_date/shamsi_date.dart';

Future<DateTimeRange?> showJalaliDateRangeDialog(BuildContext context) {
  return showDialog<DateTimeRange>(
    context: context,
    builder: (_) => const _JalaliDateRangeDialog(),
  );
}

class _JalaliDateRangeDialog extends StatefulWidget {
  const _JalaliDateRangeDialog();
  @override
  State<_JalaliDateRangeDialog> createState() => _JalaliDateRangeDialogState();
}

class _JalaliDateRangeDialogState extends State<_JalaliDateRangeDialog> {
  final from = TextEditingController();
  final to = TextEditingController();
  @override
  void dispose() {
    from.dispose();
    to.dispose();
    super.dispose();
  }

  DateTime? parseDate(String value) {
    final parts = value.trim().split('/');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    try {
      final date = Jalali(y, m, d).toGregorian().toDateTime();
      final check = Jalali.fromDateTime(date);
      if (check.year != y || check.month != m || check.day != d) {
        return null;
      }
      return DateTime(date.year, date.month, date.day);
    } catch (_) {
      return null;
    }
  }

  void createReport() {
    final start = parseDate(from.text);
    final end = parseDate(to.text);
    if (start == null || end == null || end.isBefore(start)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لطفاً تاریخ‌ها را درست وارد کنید.')),
      );
      return;
    }
    Navigator.pop(
      context,
      DateTimeRange(start: start, end: end.add(const Duration(days: 1))),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('انتخاب تاریخ گزارش'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: from,
            keyboardType: TextInputType.number,
            inputFormatters: [_JalaliDateInputFormatter()],
            decoration: const InputDecoration(
              labelText: 'از تاریخ',
              hintText: '1405/09/09',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: to,
            keyboardType: TextInputType.number,
            inputFormatters: [_JalaliDateInputFormatter()],
            decoration: const InputDecoration(
              labelText: 'تا تاریخ',
              hintText: '1405/10/10',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('لغو'),
        ),
        FilledButton(onPressed: createReport, child: const Text('ساخت گزارش')),
      ],
    );
  }
}

class _JalaliDateInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final normalized = newValue.text.replaceAllMapped(RegExp(r'[۰-۹٠-٩]'), (
      match,
    ) {
      final code = match.group(0)!.codeUnitAt(0);
      final digit = code >= 0x06F0 ? code - 0x06F0 : code - 0x0660;
      return digit.toString();
    });
    final digits = normalized.replaceAll(RegExp(r'[^0-9]'), '');
    final limited = digits.length > 8 ? digits.substring(0, 8) : digits;
    var formatted = limited;
    if (limited.length >= 4) {
      formatted = '${limited.substring(0, 4)}/${limited.substring(4)}';
    }
    if (limited.length >= 6) {
      formatted =
          '${limited.substring(0, 4)}/${limited.substring(4, 6)}/${limited.substring(6)}';
    }
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

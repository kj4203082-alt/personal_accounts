import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shamsi_date/shamsi_date.dart';

import 'date_format.dart';

/// Converts Persian / Arabic-Indic digits to ASCII digits.
String _asciiDigits(String s) =>
    s.replaceAllMapped(RegExp(r'[۰-۹٠-٩]'), (m) {
      final code = m.group(0)!.codeUnitAt(0);
      final digit = code >= 0x06F0 ? code - 0x06F0 : code - 0x0660;
      return digit.toString();
    });

/// Parses a Shamsi date (`1405/09/12`) and a time (`14:30`) into a local
/// [DateTime]. Returns null when either part is not a real date / time.
DateTime? parseJalaliDateTime(String date, String time) {
  final d = _asciiDigits(date).trim().split('/');
  final t = _asciiDigits(time).trim().split(':');
  if (d.length != 3 || t.length != 2) return null;
  final y = int.tryParse(d[0]);
  final m = int.tryParse(d[1]);
  final day = int.tryParse(d[2]);
  final h = int.tryParse(t[0]);
  final min = int.tryParse(t[1]);
  if (y == null || m == null || day == null || h == null || min == null) {
    return null;
  }
  if (h < 0 || h > 23 || min < 0 || min > 59) return null;
  if (m < 1 || m > 12 || day < 1 || day > 31) return null;
  try {
    final g = Jalali(y, m, day).toGregorian();
    // Round trip: rejects impossible dates such as 1405/12/31.
    final back = Gregorian(g.year, g.month, g.day).toJalali();
    if (back.year != y || back.month != m || back.day != day) return null;
    return DateTime(g.year, g.month, g.day, h, min);
  } catch (_) {
    return null;
  }
}

/// Lets the user change a transaction's date and time (Shamsi date + 24h
/// time). Returns the new value, [initial] itself when nothing was changed
/// (so seconds are kept), or null when cancelled.
Future<DateTime?> showJalaliDateTimeDialog(
  BuildContext context, {
  required DateTime initial,
}) {
  return showDialog<DateTime>(
    context: context,
    builder: (_) => _JalaliDateTimeDialog(initial: initial),
  );
}

class _JalaliDateTimeDialog extends StatefulWidget {
  const _JalaliDateTimeDialog({required this.initial});
  final DateTime initial;

  @override
  State<_JalaliDateTimeDialog> createState() => _JalaliDateTimeDialogState();
}

class _JalaliDateTimeDialogState extends State<_JalaliDateTimeDialog> {
  late final _date = TextEditingController(
    text: jalaliDateAscii(widget.initial),
  );
  late final _time = TextEditingController(text: timeAscii(widget.initial));
  String? _error;

  @override
  void dispose() {
    _date.dispose();
    _time.dispose();
    super.dispose();
  }

  void _ok() {
    // Unchanged text: keep the original timestamp exactly (with seconds).
    if (_date.text == jalaliDateAscii(widget.initial) &&
        _time.text == timeAscii(widget.initial)) {
      Navigator.pop(context, widget.initial);
      return;
    }
    final value = parseJalaliDateTime(_date.text, _time.text);
    if (value == null) {
      setState(() => _error = 'تاریخ یا ساعت درست نیست.');
      return;
    }
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('تاریخ و ساعت معامله'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _date,
            keyboardType: TextInputType.number,
            inputFormatters: [_JalaliDateFormatter()],
            decoration: const InputDecoration(
              labelText: 'تاریخ (شمسی)',
              hintText: '1405/09/12',
              prefixIcon: Icon(Icons.event_rounded),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _time,
            keyboardType: TextInputType.number,
            inputFormatters: [_TimeFormatter()],
            decoration: const InputDecoration(
              labelText: 'ساعت (۲۴ ساعته)',
              hintText: '14:30',
              prefixIcon: Icon(Icons.schedule_rounded),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('لغو'),
        ),
        FilledButton(onPressed: _ok, child: const Text('تأیید')),
      ],
    );
  }
}

/// Keeps only digits and formats them as `yyyy/mm/dd`.
class _JalaliDateFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = _asciiDigits(newValue.text).replaceAll(RegExp(r'[^0-9]'), '');
    final s = digits.length > 8 ? digits.substring(0, 8) : digits;
    var out = s;
    if (s.length > 6) {
      out = '${s.substring(0, 4)}/${s.substring(4, 6)}/${s.substring(6)}';
    } else if (s.length > 4) {
      out = '${s.substring(0, 4)}/${s.substring(4)}';
    }
    return TextEditingValue(
      text: out,
      selection: TextSelection.collapsed(offset: out.length),
    );
  }
}

/// Keeps only digits and formats them as `hh:mm`.
class _TimeFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = _asciiDigits(newValue.text).replaceAll(RegExp(r'[^0-9]'), '');
    final s = digits.length > 4 ? digits.substring(0, 4) : digits;
    final out = s.length > 2 ? '${s.substring(0, 2)}:${s.substring(2)}' : s;
    return TextEditingValue(
      text: out,
      selection: TextSelection.collapsed(offset: out.length),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/card_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/utils/date_format.dart';
import '../../core/utils/date_time_dialog.dart';
import '../../core/utils/labels.dart';
import '../../core/utils/money_format.dart';
import '../../core/utils/persian_digits.dart';
import '../../data/models/enums.dart';
import '../../data/database/app_database.dart';
import '../../data/providers.dart';

class CardEntryFormPage extends ConsumerStatefulWidget {
  const CardEntryFormPage({super.key, this.initialEntry, this.groupId = 1});

  final CardEntry? initialEntry;
  final int groupId;

  @override
  ConsumerState<CardEntryFormPage> createState() => _CardEntryFormPageState();
}

class _CardEntryFormPageState extends ConsumerState<CardEntryFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _cardNo = TextEditingController();
  final _holderName = TextEditingController();
  final _fatherName = TextEditingController();
  final _amount = TextEditingController();
  final _location = TextEditingController();
  final _description = TextEditingController();
  bool _saving = false;

  /// The location last filled in automatically for the typed card number.
  String? _autoLocation;
  int _locationRequest = 0;

  /// New entry: fills «مکان و آدرس» with the latest location used for this
  /// exact card number. Never overwrites a location the user typed.
  Future<void> _fillCardLocation() async {
    if (widget.initialEntry != null) return;
    final request = ++_locationRequest;
    final location = await ref
        .read(cardRepositoryProvider)
        .lastLocationForCard(_cardNo.text);
    if (!mounted || request != _locationRequest) return;
    final current = _location.text.trim();
    if (current.isNotEmpty && current != (_autoLocation ?? '')) return;
    setState(() {
      _location.text = location ?? '';
      _autoLocation = location;
    });
  }

  @override
  void initState() {
    super.initState();
    final entry = widget.initialEntry;
    if (entry != null) {
      _cardNo.text = entry.cardNo;
      _holderName.text = entry.holderName;
      _fatherName.text = entry.fatherName;
      _amount.text = entry.amount.toString();
      _location.text = entry.location;
      _description.text = entry.description;
      _occurredAt = entry.occurredAt;
    }
  }

  /// Edit mode: the (possibly changed) date and time of the entry.
  DateTime? _occurredAt;

  /// Tappable date/time of the entry (edit mode); opens the Shamsi
  /// date + time dialog.
  Widget _dateTimeField(DateTime at) {
    final changed = at != widget.initialEntry?.occurredAt;
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: () async {
        final picked = await showJalaliDateTimeDialog(context, initial: at);
        if (picked != null && mounted) setState(() => _occurredAt = picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'تاریخ و ساعت',
          helperText:
              changed ? 'تاریخ و ساعت تغییر کرد (با ذخیره ثبت می‌شود)' : null,
          prefixIcon: const Icon(Icons.schedule_rounded),
          suffixIcon: const Icon(Icons.edit_calendar_rounded),
        ),
        child: Text(
          '${jalaliDate(at)}   ${timeFa(at)}   (${gregorianDate(at)})',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _cardNo.dispose();
    _holderName.dispose();
    _fatherName.dispose();
    _amount.dispose();
    _location.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final amount = parseAmount(_amount.text, Currency.afn);
    if (amount == null) return;

    setState(() => _saving = true);
    try {
      final repo = ref.read(cardRepositoryProvider);
      final existing = widget.initialEntry;
      final int docNo;
      if (existing == null) {
        final entry = await repo.addEntry(
          groupId: widget.groupId,
          cardNo: _cardNo.text,
          holderName: _holderName.text,
          fatherName: _fatherName.text,
          amount: amount,
          location: _location.text,
          description: _description.text,
        );
        docNo = entry.docNo;
      } else {
        await repo.updateEntry(
          entryId: existing.id,
          cardNo: _cardNo.text,
          holderName: _holderName.text,
          fatherName: _fatherName.text,
          amount: amount,
          location: _location.text,
          description: _description.text,
          // Only when the user changed it; otherwise the original stays.
          occurredAt:
              _occurredAt != existing.occurredAt ? _occurredAt : null,
        );
        docNo = existing.docNo;
      }
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      final doc = toPersianDigits(docNo.toString());
      context.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text('${CardStrings.saved} - ${CardStrings.docNo} $doc'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.initialEntry == null ? CardStrings.newEntry : 'ویرایش ثبت',
        ),
      ),
      bottomNavigationBar: BottomActionBar(
        child: FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: _saving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.check_rounded),
          label: const Text(CardStrings.save),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.page,
            AppSpace.xs,
            AppSpace.page,
            AppSpace.xl,
          ),
          children: [
            if (_occurredAt != null)
              FormSection(
                title: 'تاریخ و ساعت ثبت',
                icon: Icons.event_rounded,
                children: [_dateTimeField(_occurredAt!)],
              ),
            FormSection(
              title: 'کارت و دارنده',
              icon: Icons.credit_card_rounded,
              children: [
                TextFormField(
                  controller: _cardNo,
                  onChanged: (_) => _fillCardLocation(),
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: CardStrings.cardNo,
                    prefixIcon: Icon(Icons.credit_card_outlined),
                  ),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? CardStrings.enterCardNo : null,
                ),
                TextFormField(
                  controller: _holderName,
                  decoration: const InputDecoration(
                    labelText: CardStrings.holderName,
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                  validator: (v) => (v ?? '').trim().isEmpty
                      ? CardStrings.enterHolderName
                      : null,
                ),
                TextFormField(
                  controller: _fatherName,
                  decoration: const InputDecoration(
                    labelText: CardStrings.fatherName,
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                ),
              ],
            ),
            FormSection(
              title: CardStrings.amount,
              icon: Icons.payments_rounded,
              children: [
                TextFormField(
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: Theme.of(context).textTheme.titleLarge,
                  decoration: InputDecoration(
                    labelText: CardStrings.amount,
                    suffixText: currencyName(Currency.afn),
                    prefixIcon: const Icon(Icons.payments_outlined),
                  ),
                  validator: (v) => parseAmount(v ?? '', Currency.afn) == null
                      ? CardStrings.invalidAmount
                      : null,
                ),
              ],
            ),
            FormSection(
              title: 'جزئیات',
              icon: Icons.notes_rounded,
              children: [
                TextFormField(
                  controller: _location,
                  minLines: 1,
                  maxLines: 2,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'مکان و آدرس',
                    hintText: 'مکان یا آدرس مربوط به این تراکنش',
                    prefixIcon: const Icon(Icons.place_outlined),
                    helperText: _autoLocation != null &&
                            _location.text.trim() == _autoLocation
                        ? 'آخرین مکان ثبت‌شده برای این کارت'
                        : null,
                  ),
                ),
                TextFormField(
                  controller: _description,
                  minLines: 4,
                  maxLines: 10,
                  decoration: const InputDecoration(
                    labelText: CardStrings.description,
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

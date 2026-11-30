import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/card_strings.dart';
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
    }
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
        );
        docNo = existing.docNo;
      }
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      final doc = toPersianDigits(docNo.toString());
      context.pop();
      messenger.showSnackBar(
        SnackBar(content: Text('${CardStrings.saved} - ${CardStrings.docNo} $doc')),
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
      appBar: AppBar(title: Text(widget.initialEntry == null ? CardStrings.newEntry : 'ویرایش ثبت')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _cardNo,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: CardStrings.cardNo,
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? CardStrings.enterCardNo : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _holderName,
              decoration: const InputDecoration(
                labelText: CardStrings.holderName,
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? CardStrings.enterHolderName : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _fatherName,
              decoration: const InputDecoration(
                labelText: CardStrings.fatherName,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: CardStrings.amount,
                suffixText: 'Ø§ÙØºØ§Ù†ÛŒ',
                border: OutlineInputBorder(),
              ),
              validator: (v) => parseAmount(v ?? '', Currency.afn) == null
                  ? CardStrings.invalidAmount
                  : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _location,
              minLines: 1,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'مکان و آدرس',
                hintText: 'مکان یا آدرس مربوط به این تراکنش',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _description,
              minLines: 5,
              maxLines: 10,
              decoration: const InputDecoration(
                labelText: CardStrings.description,
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: const Text(CardStrings.save),
            ),
          ],
        ),
      ),
    );
  }
}


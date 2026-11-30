import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/strings.dart';
import '../../core/utils/labels.dart';
import '../../core/utils/money_format.dart';
import '../../core/utils/persian_digits.dart';
import '../../core/utils/whatsapp_message.dart';
import '../../core/whatsapp_strings.dart';
import '../../data/ledger_repository.dart';
import '../../data/models/enums.dart';
import '../../data/providers.dart';
import 'section_config.dart';

class EntryFormPage extends ConsumerStatefulWidget {
  const EntryFormPage({
    super.key,
    required this.config,
    this.initialPersonId,
    this.initialType = TxType.receive,
  });
  final SectionConfig config;
  final int? initialPersonId;
  final TxType initialType;
  @override
  ConsumerState<EntryFormPage> createState() => _EntryFormPageState();
}

class _EntryFormPageState extends ConsumerState<EntryFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _location = TextEditingController();
  final _amount = TextEditingController();
  final _description = TextEditingController();
  final _commission = TextEditingController();
  final _phone = TextEditingController();
  late TxType _type = widget.initialType;
  late Currency _currency = widget.config.currencies.first;
  List<String> _names = const [];
  bool _nameLocked = false;
  bool _saving = false;
  @override
  void initState() {
    super.initState();
    ref
        .read(ledgerRepositoryProvider)
        .personSummaries(widget.config.section)
        .then((list) {
      if (!mounted) return;
      setState(() {
        _names = [for (final s in list) s.person.name];
        final id = widget.initialPersonId;
        if (id != null) {
          for (final s in list) {
            if (s.person.id == id) {
              _name.text = s.person.name;
              _nameLocked = true;
            }
          }
        }
      });
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _location.dispose();
    _amount.dispose();
    _description.dispose();
    _commission.dispose();
    _phone.dispose();
    super.dispose();
  }

  int? _parseCommission(String text) {
    if (text.trim().isEmpty) return 0;
    return parseAmount(text, _currency);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final amount = parseAmount(_amount.text, _currency);
    if (amount == null) return;
    final cfg = widget.config;
    final commission =
        cfg.hasCommission ? _parseCommission(_commission.text) : 0;
    if (commission == null) return;
    setState(() => _saving = true);
    try {
      final repo = ref.read(ledgerRepositoryProvider);
      final personId = _nameLocked
          ? widget.initialPersonId!
          : await repo.getOrCreatePerson(
              cfg.section,
              _name.text,
              phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
            );
      final entry = await repo.addEntry(
        personId: personId,
        section: cfg.section,
        type: _type,
        currency: _currency,
        amount: amount,
        location: _location.text.trim(),
        commission: commission,
        description: _description.text,
      );

      final person = await repo.getPerson(personId);
      final balances =
          await ref.read(databaseProvider).balancesOf(personId);

      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      final doc = toPersianDigits(entry.docNo.toString());

      final message = buildWhatsappMessage(
        type: _type,
        personName: person.name,
        at: entry.occurredAt,
        amount: amount,
        location: _location.text.trim(),
        currency: _currency,
        description: _description.text,
        balances: balances,
      );
      final uri = whatsappUri(person.phone, message);

      context.pop();

      final text = uri != null
          ? '${Strings.saved} - ${Strings.docNo} $doc'
          : '${Strings.saved} - ${Strings.docNo} $doc  (${WhatsappStrings.noPhone})';

      messenger.showSnackBar(
        SnackBar(
          content: Text(text),
          duration: const Duration(seconds: 6),
          action: uri != null
              ? SnackBarAction(
                  label: WhatsappStrings.sendWhatsapp,
                  onPressed: () =>
                      launchUrl(uri, mode: LaunchMode.externalApplication),
                )
              : null,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.config;
    final typed = normalizeName(_name.text);
    final query = typed.toLowerCase();
    final suggestions = (!_nameLocked && query.isNotEmpty)
        ? _names
            .where((n) => n.toLowerCase().contains(query) && n != typed)
            .take(5)
            .toList()
        : const <String>[];
    return Scaffold(
      appBar: AppBar(title: const Text(Strings.newEntry)),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              readOnly: _nameLocked,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: Strings.personName,
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
              validator: (v) =>
                  normalizeName(v ?? '').isEmpty ? Strings.enterName : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _location,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'مکان',
                border: OutlineInputBorder(),
              ),
            ),
            if (suggestions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final n in suggestions)
                      ActionChip(
                        label: Text(n),
                        onPressed: () => setState(() => _name.text = n),
                      ),
                  ],
                ),
              ),
            if (!_nameLocked) ...[
              const SizedBox(height: 16),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: WhatsappStrings.phone,
                  hintText: WhatsappStrings.phoneHint,
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            const SizedBox(height: 16),
            SegmentedButton<TxType>(
              segments: const [
                ButtonSegment(value: TxType.receive, label: Text(Strings.receive)),
                ButtonSegment(value: TxType.give, label: Text(Strings.give)),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() => _type = s.first),
            ),
            if (cfg.currencies.length > 1) ...[
              const SizedBox(height: 16),
              Text(
                Strings.currency,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final c in cfg.currencies)
                    ChoiceChip(
                      label: Text(currencyName(c)),
                      selected: _currency == c,
                      onSelected: (_) => setState(() => _currency = c),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            TextFormField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: Strings.amount,
                suffixText: currencyName(_currency),
                border: const OutlineInputBorder(),
              ),
              validator: (v) =>
                  parseAmount(v ?? '', _currency) == null
                      ? Strings.invalidAmount
                      : null,
            ),
            if (cfg.hasCommission) ...[
              const SizedBox(height: 16),
              TextFormField(
                controller: _commission,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: Strings.commission,
                  helperText: Strings.commissionHint,
                  suffixText: currencyName(_currency),
                  border: const OutlineInputBorder(),
                ),
                validator: (v) => _parseCommission(v ?? '') == null
                    ? Strings.invalidCommission
                    : null,
              ),
            ],
            const SizedBox(height: 16),
            TextFormField(
              controller: _description,
              minLines: 3,
              maxLines: 6,
              decoration: InputDecoration(
                labelText: cfg.descriptionLabel,
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: const Text(Strings.save),
            ),
          ],
        ),
      ),
    );
  }
}
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/money_colors.dart';
import '../../core/widgets/app_widgets.dart';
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
    this.initialEntryId,
  });
  final SectionConfig config;
  final int? initialPersonId;
  final TxType initialType;
  final int? initialEntryId;
  @override
  ConsumerState<EntryFormPage> createState() => _EntryFormPageState();
}

class _EntryFormPageState extends ConsumerState<EntryFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _referenceNo = TextEditingController();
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
  bool _loadingEntry = false;
  int? _editingPersonId;
  @override
  void initState() {
    super.initState();
    _loadingEntry = widget.initialEntryId != null;
    _loadFormData();
  }

  Future<void> _loadFormData() async {
    final repo = ref.read(ledgerRepositoryProvider);
    try {
      final list = await repo.personSummaries(widget.config.section);
      if (!mounted) return;
      setState(() {
        _names = [for (final s in list) s.person.name];
      });
      if (widget.initialEntryId != null) {
        final e = await repo.getEntry(widget.initialEntryId!);
        if (!mounted) return;
        if (e.voided || e.section != widget.config.section) {
          throw StateError('این معامله قابل ویرایش نیست.');
        }
        final person = await repo.getPerson(e.personId);
        if (!mounted) return;
        setState(() {
          _editingPersonId = e.personId;
          _name.text = person.name;
          _nameLocked = true;
          _referenceNo.text = e.referenceNo;
          _location.text = e.location;
          _amount.text = formatAmountAscii(e.amount, e.currency);
          _description.text = e.description;
          _commission.text = e.commission > 0
              ? formatAmountAscii(e.commission, e.currency)
              : '';
          _type = e.type;
          _currency = e.currency;
        });
      } else if (widget.initialPersonId != null) {
        for (final s in list) {
          if (s.person.id == widget.initialPersonId) {
            _name.text = s.person.name;
            _nameLocked = true;
            break;
          }
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _loadingEntry = false);
    }
  }

  @override
  void dispose() {
    _referenceNo.dispose();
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
    final commission = cfg.hasCommission
        ? _parseCommission(_commission.text)
        : 0;
    if (commission == null) return;
    setState(() => _saving = true);
    try {
      final repo = ref.read(ledgerRepositoryProvider);
      final personId =
          _editingPersonId ??
          (_nameLocked
              ? widget.initialPersonId!
              : await repo.getOrCreatePerson(
                  cfg.section,
                  _name.text,
                  phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
                ));
      if (widget.initialEntryId != null) {
        await repo.updateEntry(
          entryId: widget.initialEntryId!,
          personId: personId,
          section: cfg.section,
          type: _type,
          currency: _currency,
          amount: amount,
          location: _location.text.trim(),
          referenceNo: _referenceNo.text.trim(),
          commission: commission,
          description: _description.text,
        );
        if (!mounted) return;
        context.pop();
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('معامله ویرایش شد.')));
        return;
      }
      final entry = await repo.addEntry(
        personId: personId,
        section: cfg.section,
        type: _type,
        currency: _currency,
        amount: amount,
        location: _location.text.trim(),
        referenceNo: _referenceNo.text.trim(),
        commission: commission,
        description: _description.text,
      );

      final person = await repo.getPerson(personId);
      final balances = await ref.read(databaseProvider).balancesOf(personId);

      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      final doc = toPersianDigits(entry.docNo.toString());

      final message = buildWhatsappMessage(
        type: _type,
        personName: person.name,
        at: entry.occurredAt,
        amount: amount,
        location: _location.text.trim(),
        referenceNo: _referenceNo.text.trim(),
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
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
    final saveColor = Theme.of(context).colorScheme.ofTx(_type);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.initialEntryId == null ? Strings.newEntry : 'ویرایش معامله',
        ),
      ),
      bottomNavigationBar: _loadingEntry
          ? null
          : BottomActionBar(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: saveColor,
                  foregroundColor: Colors.white,
                ),
                onPressed: (_saving || _loadingEntry) ? null : _save,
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
                label: const Text(Strings.save),
              ),
            ),
      body: _loadingEntry
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.page,
                  AppSpace.xs,
                  AppSpace.page,
                  AppSpace.xl,
                ),
                children: [
                  FormSection(
                    title: 'نوع معامله',
                    icon: Icons.swap_vert_rounded,
                    children: [
                      Row(
                        children: [
                          for (final (type, label, icon) in [
                            (
                              TxType.receive,
                              Strings.receive,
                              Icons.south_west_rounded,
                            ),
                            (
                              TxType.give,
                              Strings.give,
                              Icons.north_east_rounded,
                            ),
                          ]) ...[
                            if (type == TxType.give)
                              const SizedBox(width: AppSpace.md),
                            Expanded(
                              child: _TypeOption(
                                label: label,
                                icon: icon,
                                type: type,
                                selected: _type == type,
                                onTap: () => setState(() => _type = type),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                  FormSection(
                    title: 'شخص',
                    icon: Icons.person_rounded,
                    children: [
                      TextFormField(
                        controller: _name,
                        readOnly: _nameLocked,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: Strings.personName,
                          prefixIcon: Icon(Icons.badge_outlined),
                        ),
                        onChanged: (_) => setState(() {}),
                        validator: (v) => normalizeName(v ?? '').isEmpty
                            ? Strings.enterName
                            : null,
                      ),
                      if (suggestions.isNotEmpty)
                        Wrap(
                          spacing: AppSpace.sm,
                          runSpacing: AppSpace.sm,
                          children: [
                            for (final n in suggestions)
                              ActionChip(
                                avatar: const Icon(
                                  Icons.person_outline_rounded,
                                  size: 18,
                                ),
                                label: Text(n),
                                onPressed: () => setState(() => _name.text = n),
                              ),
                          ],
                        ),
                      if (!_nameLocked)
                        TextFormField(
                          controller: _phone,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: WhatsappStrings.phone,
                            hintText: WhatsappStrings.phoneHint,
                            prefixIcon: Icon(Icons.call_outlined),
                          ),
                        ),
                      TextFormField(
                        controller: _location,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'مکان',
                          prefixIcon: Icon(Icons.place_outlined),
                        ),
                      ),
                    ],
                  ),
                  FormSection(
                    title: Strings.amount,
                    icon: Icons.payments_rounded,
                    children: [
                      if (cfg.currencies.length > 1)
                        Wrap(
                          spacing: AppSpace.sm,
                          runSpacing: AppSpace.sm,
                          children: [
                            for (final c in cfg.currencies)
                              ChoiceChip(
                                label: Text(currencyName(c)),
                                selected: _currency == c,
                                onSelected: (_) =>
                                    setState(() => _currency = c),
                              ),
                          ],
                        ),
                      TextFormField(
                        controller: _amount,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              color: saveColor,
                            ),
                        decoration: InputDecoration(
                          labelText: Strings.amount,
                          suffixText: currencyName(_currency),
                          prefixIcon: const Icon(Icons.payments_outlined),
                        ),
                        validator: (v) =>
                            parseAmount(v ?? '', _currency) == null
                                ? Strings.invalidAmount
                                : null,
                      ),
                      if (cfg.hasCommission)
                        TextFormField(
                          controller: _commission,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: Strings.commission,
                            helperText: Strings.commissionHint,
                            suffixText: currencyName(_currency),
                            prefixIcon: const Icon(Icons.percent_rounded),
                          ),
                          validator: (v) => _parseCommission(v ?? '') == null
                              ? Strings.invalidCommission
                              : null,
                        ),
                    ],
                  ),
                  FormSection(
                    title: 'جزئیات',
                    icon: Icons.notes_rounded,
                    children: [
                      TextFormField(
                        controller: _referenceNo,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: cfg.section == Section.hawala
                              ? 'نمبر حواله'
                              : 'نمبر خوراکه',
                          prefixIcon: const Icon(Icons.tag_rounded),
                        ),
                      ),
                      TextFormField(
                        controller: _description,
                        minLines: 3,
                        maxLines: 6,
                        decoration: InputDecoration(
                          labelText: cfg.descriptionLabel,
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

/// Large receive / give choice: green for رسید, red for برد.
class _TypeOption extends StatelessWidget {
  const _TypeOption({
    required this.label,
    required this.icon,
    required this.type,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final TxType type;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = scheme.ofTx(type);
    return Material(
      color: selected ? color : scheme.tintOfTx(type),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: Container(
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: color, width: selected ? 0 : 1.2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected ? Icons.check_circle_rounded : icon,
                color: selected ? Colors.white : color,
                size: 20,
              ),
              const SizedBox(width: AppSpace.sm),
              Text(
                label,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

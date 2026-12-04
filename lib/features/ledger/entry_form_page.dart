import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/money_colors.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/utils/date_format.dart';
import '../../core/utils/date_time_dialog.dart';
import '../../core/utils/labels.dart';
import '../../core/utils/money_format.dart';
import '../../core/utils/persian_digits.dart';
import '../../core/utils/whatsapp_message.dart';
import '../../core/whatsapp_strings.dart';
import '../../data/ledger_repository.dart';
import '../../data/models/enums.dart';
import '../../data/providers.dart';
import 'section_config.dart';

/// What a changed name in edit mode means.
enum _NameChange {
  /// Correct the customer's name everywhere (all their entries).
  rename,

  /// Move only this entry to another (existing or new) customer.
  move,
}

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
  Map<String, int> _personIds = const {};

  /// The location last filled in automatically from the selected customer
  /// (null when the field was not auto-filled).
  String? _autoLocation;
  int _locationRequest = 0;
  bool _nameLocked = false;
  bool _saving = false;
  bool _loadingEntry = false;
  int? _editingPersonId;

  /// Edit mode: the customer's name when the form was opened.
  String? _originalName;
  bool get _isEditing => widget.initialEntryId != null;

  /// Edit mode: the entry's saved timestamp and the (possibly changed) one.
  DateTime? _originalOccurredAt;
  DateTime? _occurredAt;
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
        _personIds = {for (final s in list) s.person.name: s.person.id};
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
          _originalName = person.name;
          _name.text = person.name;
          // Editable in edit mode; on save the user chooses between
          // correcting the customer's name and moving the entry.
          _nameLocked = false;
          _referenceNo.text = e.referenceNo;
          _location.text = e.location;
          _amount.text = formatAmountAscii(e.amount, e.currency);
          _description.text = e.description;
          _commission.text = e.commission > 0
              ? formatAmountAscii(e.commission, e.currency)
              : '';
          _type = e.type;
          _currency = e.currency;
          _originalOccurredAt = e.occurredAt;
          _occurredAt = e.occurredAt;
        });
      } else if (widget.initialPersonId != null) {
        for (final s in list) {
          if (s.person.id == widget.initialPersonId) {
            _name.text = s.person.name;
            _nameLocked = true;
            break;
          }
        }
        await _fillCustomerLocation();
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

  /// New entry: fills «مکان» with the selected customer's saved location
  /// (the customer opened from the profile, or an exact existing name).
  /// Never overwrites a location the user typed; a different / unknown
  /// customer replaces or clears only an auto-filled value.
  Future<void> _fillCustomerLocation() async {
    if (_isEditing) return;
    final name = normalizeName(_name.text);
    final id = _nameLocked ? widget.initialPersonId : _personIds[name];
    final request = ++_locationRequest;
    final location = id == null
        ? null
        : await ref.read(ledgerRepositoryProvider).savedLocation(id);
    // Ignore stale answers (the name changed while loading).
    if (!mounted || request != _locationRequest) return;
    final current = _location.text.trim();
    if (current.isNotEmpty && current != (_autoLocation ?? '')) return;
    setState(() {
      _location.text = location ?? '';
      _autoLocation = location;
    });
  }

  /// Asks what a changed name means. Correcting the name is offered only
  /// when no other customer already has the new name (so two customers are
  /// never merged by accident).
  Future<_NameChange?> _askNameChange(
    String newName, {
    required bool exists,
  }) {
    final old = _originalName ?? '';
    return showDialog<_NameChange>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('نام شخص تغییر کرد'),
        content: Text(
          exists
              ? 'مشتری «$newName» از قبل وجود دارد. '
                  'آیا این معامله به حساب «$newName» منتقل شود؟'
              : 'می‌خواهید نام «$old» را در همهٔ معاملاتش به «$newName» '
                  'اصلاح کنید، یا فقط همین معامله به شخص جدید «$newName» '
                  'منتقل شود؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('انصراف'),
          ),
          if (!exists)
            FilledButton.tonal(
              onPressed: () => Navigator.pop(dialogContext, _NameChange.move),
              child: const Text('انتقال همین معامله'),
            ),
          FilledButton(
            onPressed: () => Navigator.pop(
              dialogContext,
              exists ? _NameChange.move : _NameChange.rename,
            ),
            child: Text(exists ? 'انتقال معامله' : 'اصلاح نام مشتری'),
          ),
        ],
      ),
    );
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
    // Edit mode with a changed name: correct the name or move the entry?
    var editPersonId = _editingPersonId;
    _NameChange? nameChange;
    final typedName = normalizeName(_name.text);
    if (_isEditing && typedName != _originalName) {
      final exists = _names.contains(typedName);
      nameChange = await _askNameChange(typedName, exists: exists);
      if (nameChange == null || !mounted) return;
    }
    setState(() => _saving = true);
    try {
      final repo = ref.read(ledgerRepositoryProvider);
      if (nameChange == _NameChange.rename) {
        await repo.renamePerson(_editingPersonId!, typedName);
      } else if (nameChange == _NameChange.move) {
        editPersonId = await repo.getOrCreatePerson(cfg.section, typedName);
      }
      final personId =
          editPersonId ??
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
          // Only when the user changed it; otherwise the original stays.
          occurredAt: _occurredAt != _originalOccurredAt ? _occurredAt : null,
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

  /// Tappable date/time of the entry (edit mode); opens the Shamsi
  /// date + time dialog.
  Widget _dateTimeField(DateTime at) {
    final changed = at != _originalOccurredAt;
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: () async {
        final picked = await showJalaliDateTimeDialog(context, initial: at);
        if (picked != null && mounted) setState(() => _occurredAt = picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'تاریخ و ساعت',
          helperText: changed ? 'تاریخ و ساعت تغییر کرد (با ذخیره ثبت می‌شود)' : null,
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
                  if (_occurredAt != null)
                    FormSection(
                      title: 'تاریخ و ساعت معامله',
                      icon: Icons.event_rounded,
                      children: [_dateTimeField(_occurredAt!)],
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
                        onChanged: (_) {
                          setState(() {});
                          _fillCustomerLocation();
                        },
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
                                onPressed: () {
                                  setState(() => _name.text = n);
                                  _fillCustomerLocation();
                                },
                              ),
                          ],
                        ),
                      if (!_nameLocked && !_isEditing)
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
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: 'مکان',
                          prefixIcon: const Icon(Icons.place_outlined),
                          helperText: _autoLocation != null &&
                                  _location.text.trim() == _autoLocation
                              ? 'مکان ذخیره‌شدهٔ این مشتری'
                              : null,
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

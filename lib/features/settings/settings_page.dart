import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/settings_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/utils/date_format.dart';
import '../../data/backup_service.dart';
import '../../data/database/db_file.dart';
import '../../data/models/enums.dart';
import '../../data/providers.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text(SettingsStrings.title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.xs,
          AppSpace.page,
          AppSpace.xxl,
        ),
        children: const [
          SectionTitle(
            'پروفایل‌ها',
            icon: Icons.business_rounded,
            padding: EdgeInsets.fromLTRB(4, AppSpace.sm, 4, AppSpace.md),
          ),
          _ProfileSection(
            section: Section.hawala,
            title: SettingsStrings.hawalaProfile,
          ),
          SizedBox(height: AppSpace.md),
          _ProfileSection(
            section: Section.khoraka,
            title: SettingsStrings.khorakaProfile,
          ),
          SectionTitle('امنیت و کاپی', icon: Icons.shield_rounded),
          _BackupSection(),
          SizedBox(height: AppSpace.md),
          _PinSection(),
        ],
      ),
    );
  }
}

class _ProfileSection extends ConsumerStatefulWidget {
  const _ProfileSection({required this.section, required this.title});

  final Section section;
  final String title;

  @override
  ConsumerState<_ProfileSection> createState() => _ProfileSectionState();
}

class _ProfileSectionState extends ConsumerState<_ProfileSection> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  String? _logoPath;
  bool _loaded = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    ref.read(profileRepositoryProvider).getProfile(widget.section).then((p) {
      if (!mounted) return;
      setState(() {
        _name.text = p.name ?? '';
        _phone.text = p.phone ?? '';
        _logoPath = p.logoPath;
        _loaded = true;
      });
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pickLogo() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    final repo = ref.read(profileRepositoryProvider);
    await repo.setLogo(widget.section, picked.path);
    final updated = await repo.getProfile(widget.section);
    if (!mounted) return;
    setState(() => _logoPath = updated.logoPath);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final repo = ref.read(profileRepositoryProvider);
    await repo.setName(widget.section, _name.text.trim());
    await repo.setPhone(widget.section, _phone.text.trim());
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text(SettingsStrings.saved)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return _SectionCard(
      title: widget.title,
      icon: widget.section == Section.hawala
          ? Icons.currency_exchange_rounded
          : Icons.storefront_rounded,
      children: [
        // Logo.
        Container(
          padding: const EdgeInsets.all(AppSpace.md),
          decoration: BoxDecoration(
            color: AppColors.brandTint.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.brand, width: 2),
                  image: _logoPath != null
                      ? DecorationImage(
                          image: FileImage(File(_logoPath!)),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: _logoPath == null
                    ? const Icon(
                        Icons.storefront_rounded,
                        size: 30,
                        color: AppColors.brand,
                      )
                    : null,
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Text(
                  SettingsStrings.logo,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(color: AppColors.brand),
                ),
              ),
              TextButton.icon(
                onPressed: _pickLogo,
                icon: const Icon(Icons.photo_library_outlined, size: 20),
                label: Text(
                  _logoPath == null
                      ? SettingsStrings.chooseLogo
                      : SettingsStrings.changeLogo,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        TextField(
          controller: _name,
          decoration: const InputDecoration(
            labelText: SettingsStrings.name,
            prefixIcon: Icon(Icons.badge_outlined),
          ),
        ),
        const SizedBox(height: AppSpace.md),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: SettingsStrings.phone,
            prefixIcon: Icon(Icons.call_outlined),
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: const Icon(Icons.check_rounded),
          label: const Text(SettingsStrings.save),
        ),
      ],
    );
  }
}


/// Card with an icon and a bold title, used by every settings section.
class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.children,
    this.icon = Icons.tune_rounded,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              TintIcon(icon: icon, size: 40),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          ...children,
        ],
      ),
    );
  }
}

Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text(SettingsStrings.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return ok ?? false;
}

class _BackupSection extends ConsumerStatefulWidget {
  const _BackupSection();

  @override
  ConsumerState<_BackupSection> createState() => _BackupSectionState();
}

class _BackupSectionState extends ConsumerState<_BackupSection> {
  bool _busy = false;
  String? _status;
  String? _email;
  DateTime? _lastAt;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final controller = ref.read(autoBackupProvider);
    final email = await controller.email();
    final lastAt = await controller.lastBackupAt();
    if (!mounted) return;
    setState(() {
      _email = email;
      _lastAt = lastAt;
    });
  }

  /// Runs [task] with the progress bar and shows its result or error.
  Future<void> _run(String busyText, Future<String?> Function() task) async {
    setState(() {
      _busy = true;
      _status = busyText;
    });
    String? status;
    try {
      status = await task();
    } on BackupException catch (e) {
      status = e.message;
    } catch (e) {
      status = '${SettingsStrings.error}: $e';
    }
    _finish(status);
    await _reload();
  }

  void _finish(String? status) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _status = status;
    });
  }

  Future<void> _signIn() => _run(SettingsStrings.signingIn, () async {
        final email = await ref.read(autoBackupProvider).signIn();
        return email == null
            ? SettingsStrings.signInCanceled
            : SettingsStrings.backupDone;
      });

  Future<void> _backupNow() => _run(SettingsStrings.backingUp, () async {
        await ref.read(autoBackupProvider).backupNow();
        return SettingsStrings.backupDone;
      });

  Future<void> _signOut() async {
    final ok = await _confirm(
      context,
      title: SettingsStrings.signOut,
      message: SettingsStrings.signOutConfirm,
      action: SettingsStrings.signOut,
    );
    if (!ok) return;
    await _run(SettingsStrings.signingOut, () async {
      await ref.read(autoBackupProvider).signOut();
      return null;
    });
  }

  Future<void> _restore() async {
    setState(() {
      _busy = true;
      _status = SettingsStrings.downloading;
    });
    DownloadedBackup? downloaded;
    try {
      downloaded = await ref.read(backupServiceProvider).download();
    } on BackupException catch (e) {
      _finish(e.message);
      return;
    } catch (e) {
      _finish('${SettingsStrings.error}: $e');
      return;
    }
    if (!mounted) return;
    if (downloaded == null) {
      _finish(SettingsStrings.noBackupFound);
      return;
    }

    final which = downloaded.isToday
        ? SettingsStrings.todayCopy
        : SettingsStrings.yesterdayCopy;
    final when = downloaded.modifiedTime;
    final whenText =
        when == null ? '' : ': ${jalaliDate(when)}  ${timeFa(when)}';
    final ok = await _confirm(
      context,
      title: SettingsStrings.restore,
      message: '${SettingsStrings.restoreConfirm}\n\n$which$whenText',
      action: SettingsStrings.restore,
    );
    if (!ok) {
      await downloaded.file.delete();
      _finish(null);
      return;
    }

    // Close the live database, swap the file, then reopen everything.
    await ref.read(databaseProvider).close();
    await replaceDatabaseFile(downloaded.file);
    await downloaded.file.delete();
    ref.invalidate(databaseProvider);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text(SettingsStrings.restoreDone)),
    );
    context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final email = _email;
    final lastAt = _lastAt;
    return _SectionCard(
      title: SettingsStrings.backupTitle,
      icon: Icons.cloud_sync_rounded,
      children: [
        if (email == null)
          const Text(SettingsStrings.backupHelp)
        else ...[
          Text('${SettingsStrings.account}: $email'),
          const SizedBox(height: 4),
          Text(
            lastAt == null
                ? SettingsStrings.noBackupYet
                : '${SettingsStrings.lastBackup}: '
                    '${jalaliDate(lastAt)}  ${timeFa(lastAt)}',
          ),
        ],
        const SizedBox(height: 16),
        if (email == null) ...[
          FilledButton(
            onPressed: _busy ? null : _signIn,
            child: const Text(SettingsStrings.signIn),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _busy ? null : _restore,
            child: const Text(SettingsStrings.restoreNewPhone),
          ),
        ] else ...[
          FilledButton(
            onPressed: _busy ? null : _backupNow,
            child: const Text(SettingsStrings.backupNow),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _busy ? null : _restore,
            child: const Text(SettingsStrings.restore),
          ),
          TextButton(
            onPressed: _busy ? null : _signOut,
            child: const Text(SettingsStrings.signOut),
          ),
        ],
        if (_busy) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(),
        ],
        if (_status != null) ...[
          const SizedBox(height: 12),
          Text(_status!),
        ],
      ],
    );
  }
}

class _PinSection extends StatelessWidget {
  const _PinSection();

  Future<void> _changePin(BuildContext context) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => const _ChangePinDialog(),
    );
    if (changed == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(SettingsStrings.pinChanged)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: SettingsStrings.pinTitle,
      icon: Icons.lock_rounded,
      children: [
        OutlinedButton(
          onPressed: () => _changePin(context),
          child: const Text(SettingsStrings.changePin),
        ),
      ],
    );
  }
}

class _ChangePinDialog extends ConsumerStatefulWidget {
  const _ChangePinDialog();

  @override
  ConsumerState<_ChangePinDialog> createState() => _ChangePinDialogState();
}

class _ChangePinDialogState extends ConsumerState<_ChangePinDialog> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _repeat = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _repeat.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final pin = _new.text.trim();
    String? error;
    if (pin.length < 4) {
      error = SettingsStrings.pinTooShort;
    } else if (pin != _repeat.text.trim()) {
      error = SettingsStrings.pinMismatch;
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() => _busy = true);
    final repo = ref.read(settingsRepositoryProvider);
    if (!await repo.checkPin(_current.text.trim())) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = SettingsStrings.pinWrong;
      });
      return;
    }
    await repo.setPin(pin);
    if (mounted) Navigator.pop(context, true);
  }

  Widget _field(TextEditingController c, String label) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          obscureText: true,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          decoration: InputDecoration(
            labelText: label,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(SettingsStrings.changePin),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _field(_current, SettingsStrings.currentPin),
            _field(_new, SettingsStrings.newPin),
            _field(_repeat, SettingsStrings.repeatPin),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text(SettingsStrings.cancel),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: const Text(SettingsStrings.save),
        ),
      ],
    );
  }
}

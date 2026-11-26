import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/settings_strings.dart';
import '../../data/models/enums.dart';
import '../../data/profile_repository.dart';
import '../../data/providers.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text(SettingsStrings.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          _ProfileSection(
            section: Section.hawala,
            title: SettingsStrings.hawalaProfile,
          ),
          SizedBox(height: 24),
          _ProfileSection(
            section: Section.khoraka,
            title: SettingsStrings.khorakaProfile,
          ),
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundImage:
                      _logoPath != null ? FileImage(File(_logoPath!)) : null,
                  child: _logoPath == null
                      ? const Icon(Icons.store, size: 28)
                      : null,
                ),
                const SizedBox(width: 12),
                TextButton(
                  onPressed: _pickLogo,
                  child: Text(
                    _logoPath == null
                        ? SettingsStrings.chooseLogo
                        : SettingsStrings.changeLogo,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              decoration: const InputDecoration(
                labelText: SettingsStrings.name,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: SettingsStrings.phone,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: const Text(SettingsStrings.save),
            ),
          ],
        ),
      ),
    );
  }
}
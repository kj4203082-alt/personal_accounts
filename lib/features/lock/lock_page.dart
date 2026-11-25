import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';

class LockPage extends ConsumerStatefulWidget {
  const LockPage({super.key, required this.onUnlocked});

  final VoidCallback onUnlocked;

  @override
  ConsumerState<LockPage> createState() => _LockPageState();
}

class _LockPageState extends ConsumerState<LockPage> {
  final _pin = TextEditingController();
  final _confirm = TextEditingController();
  bool? _hasPin;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    ref.read(settingsRepositoryProvider).hasPin().then((value) {
      if (mounted) setState(() => _hasPin = value);
    });
  }

  @override
  void dispose() {
    _pin.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final pin = _pin.text.trim();
    if (pin.length < 4) {
      setState(() => _error = 'رمز باید حداقل ۴ رقم باشد');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final repo = ref.read(settingsRepositoryProvider);

    if (_hasPin == false) {
      if (pin != _confirm.text.trim()) {
        setState(() {
          _busy = false;
          _error = 'رمزها یکسان نیستند';
        });
        return;
      }
      await repo.setPin(pin);
      widget.onUnlocked();
      return;
    }

    final ok = await repo.checkPin(pin);
    if (!mounted) return;
    if (ok) {
      widget.onUnlocked();
    } else {
      setState(() {
        _busy = false;
        _error = 'رمز درست نیست';
        _pin.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_hasPin == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final isSetup = _hasPin == false;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline, size: 56),
                const SizedBox(height: 16),
                Text(
                  isSetup ? 'ساختن رمز اپلیکیشن' : 'رمز اپلیکیشن را بنویسید',
                  style: Theme.of(context).textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _pin,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'رمز',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (isSetup) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _confirm,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    decoration: const InputDecoration(
                      labelText: 'تکرار رمز',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Text(isSetup ? 'ذخیره' : 'ورود'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
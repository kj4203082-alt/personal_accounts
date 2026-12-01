import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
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
    final theme = Theme.of(context);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.heroGradient),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpace.xl),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const AppLogo(size: 84, onDark: true),
                    const SizedBox(height: AppSpace.lg),
                    const Text(
                      'حساب و کتاب',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpace.xs),
                    Text(
                      'حواله‌جات  •  خوراکه  •  کارت‌خوان',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.75),
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: AppSpace.xxl),
                    Container(
                      padding: const EdgeInsets.all(AppSpace.xl),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.xl),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.15),
                            blurRadius: 30,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Center(
                            child: TintIcon(icon: Icons.lock_rounded, size: 52),
                          ),
                          const SizedBox(height: AppSpace.md),
                          Text(
                            isSetup
                                ? 'ساختن رمز اپلیکیشن'
                                : 'رمز اپلیکیشن را بنویسید',
                            style: theme.textTheme.titleLarge,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: AppSpace.xl),
                          TextField(
                            controller: _pin,
                            obscureText: true,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            autofocus: true,
                            style: const TextStyle(
                              fontSize: 22,
                              letterSpacing: 8,
                              fontWeight: FontWeight.w700,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'رمز',
                              prefixIcon: Icon(Icons.password_rounded),
                            ),
                            onSubmitted: (_) => _busy ? null : _submit(),
                          ),
                          if (isSetup) ...[
                            const SizedBox(height: AppSpace.md),
                            TextField(
                              controller: _confirm,
                              obscureText: true,
                              keyboardType: TextInputType.number,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 22,
                                letterSpacing: 8,
                                fontWeight: FontWeight.w700,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'تکرار رمز',
                                prefixIcon: Icon(Icons.password_rounded),
                              ),
                            ),
                          ],
                          if (_error != null) ...[
                            const SizedBox(height: AppSpace.md),
                            Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.debt,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpace.xl),
                          FilledButton.icon(
                            onPressed: _busy ? null : _submit,
                            icon: Icon(
                              isSetup
                                  ? Icons.check_rounded
                                  : Icons.lock_open_rounded,
                            ),
                            label: Text(isSetup ? 'ذخیره' : 'ورود'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

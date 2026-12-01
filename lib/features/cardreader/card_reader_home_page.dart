import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/money_format.dart';
import '../../core/widgets/app_widgets.dart';
import '../../data/models/enums.dart';
import '../../data/providers.dart';

/// Card reader (POS) home: total cash-out and the two entry groups.
class CardReaderHomePage extends ConsumerWidget {
  const CardReaderHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = ref.watch(cardTotalProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('کارت‌خوان')),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.page,
            AppSpace.xs,
            AppSpace.page,
            AppSpace.xxl,
          ),
          children: [
            HeroCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const AppLogo(size: 44, onDark: true),
                      const SizedBox(width: AppSpace.md),
                      const Expanded(
                        child: Text(
                          'مجموع کیش‌اوت',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.credit_card_rounded,
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.lg),
                  total.when(
                    data: (value) => Text(
                      formatMoney(value, Currency.afn),
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    loading: () => const CircularProgressIndicator(
                      color: Colors.white,
                    ),
                    error: (_, _) => const Text('خطا'),
                  ),
                  const SizedBox(height: AppSpace.xs),
                  const Text(
                    'مجموع هر دو بخش',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SectionTitle('بخش‌ها', icon: Icons.folder_open_rounded),
            _GroupButton(
              title: 'ثبت جدید اول',
              subtitle: 'ثبت‌های بخش اول',
              icon: Icons.looks_one_rounded,
              onTap: () => context.push('/cardreader/group/1'),
            ),
            const SizedBox(height: AppSpace.md),
            _GroupButton(
              title: 'ثبت جدید دوم',
              subtitle: 'ثبت‌های بخش دوم',
              icon: Icons.looks_two_rounded,
              onTap: () => context.push('/cardreader/group/2'),
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupButton extends StatelessWidget {
  const _GroupButton({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          TintIcon(icon: icon, size: 52),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(subtitle, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          const Icon(Icons.chevron_left_rounded, color: AppColors.textMuted),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../core/widgets/placeholder_page.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) =>
      const PlaceholderPage(title: 'تنظیمات', icon: Icons.settings);
}
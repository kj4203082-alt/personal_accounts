import 'package:flutter/material.dart';

import '../ledger/ledger_list_page.dart';
import '../ledger/section_config.dart';

class KhorakaPage extends StatelessWidget {
  const KhorakaPage({super.key});

  @override
  Widget build(BuildContext context) => LedgerListPage(config: khorakaConfig);
}

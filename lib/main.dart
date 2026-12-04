import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'data/sync/background_sync.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Lets Android upload pending backup changes even when the app is closed.
  await initBackgroundSync();
  runApp(const ProviderScope(child: App()));
}

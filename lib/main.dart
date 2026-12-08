import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/persistence/key_value_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Warm the preferences cache before the first frame so persisted
  // watchlists / portfolio are restored synchronously — no loading flicker.
  final prefs = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [keyValueStoreProvider.overrideWithValue(SharedPreferencesStore(prefs))],
      child: const TradingApp(),
    ),
  );
}

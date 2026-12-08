import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/settings/application/app_settings.dart';
import 'router.dart';
import 'theme/app_theme.dart';

class TradingApp extends ConsumerWidget {
  const TradingApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Trading App',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ref.watch(themeModeProvider),
      showPerformanceOverlay: ref.watch(performanceOverlayProvider),
      routerConfig: ref.watch(routerProvider),
    );
  }
}

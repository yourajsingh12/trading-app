import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/config/app_config.dart';
import '../../../core/formatting/formatters.dart';
import '../../../shared/widgets/common.dart';
import '../../market/application/market_providers.dart';
import '../../portfolio/application/portfolio_controller.dart';
import '../../watchlist/application/watchlist_controller.dart';
import '../application/app_settings.dart';

/// Account summary + developer controls for the mock feed.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.trade;
    final balance = ref.watch(portfolioControllerProvider.select((p) => p.balance));
    final feed = ref.watch(feedSettingsProvider);
    final stats = ref.watch(feedStatsProvider).valueOrNull;
    final perf = ref.watch(performanceOverlayProvider);
    final themeMode = ref.watch(themeModeProvider);
    final feedCtl = ref.read(feedSettingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
                  child: Icon(Icons.person_outline, color: Theme.of(context).colorScheme.primary),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Demo Trader', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                      Text('Simulated account · NSE',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: colors.muted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: colors.surfaceAlt, borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                LabeledValue(label: 'Available funds', value: Fmt.money(balance), large: true),
                const Spacer(),
                Icon(Icons.account_balance_wallet_outlined, color: colors.muted),
              ],
            ),
          ),

          // --- Feed ---------------------------------------------------------
          const SectionHeader('Market data feed'),
          SwitchListTile(
            title: const Text('Live prices'),
            subtitle: Text(feed.isLive ? 'Streaming from mock exchange' : 'Paused — prices frozen, trading disabled'),
            value: feed.isLive,
            onChanged: (_) => feedCtl.toggleLive(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: [
                const Text('Tick rate', style: TextStyle(fontSize: 15)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '${feed.ticksPerSecondPerStock.toStringAsFixed(1)}/s per stock  ·  '
                    '${(feed.ticksPerSecondPerStock * 10).toStringAsFixed(0)}/s total',
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: colors.muted, fontFeatures: tabularFigures),
                  ),
                ),
              ],
            ),
          ),
          Slider(
            min: AppConfig.minTicksPerSecondPerStock,
            max: AppConfig.maxTicksPerSecondPerStock,
            divisions: ((AppConfig.maxTicksPerSecondPerStock - AppConfig.minTicksPerSecondPerStock) * 5).round(),
            value: feed.ticksPerSecondPerStock,
            label: feed.ticksPerSecondPerStock.toStringAsFixed(1),
            onChanged: feedCtl.setTickRate,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (label, rate) in const [
                  ('Calm 0.5', 0.5),
                  ('Normal 1', 1.0),
                  ('Busy 5', 5.0),
                  ('Stress 10', AppConfig.stressTicksPerSecondPerStock),
                  ('Max 20', AppConfig.maxTicksPerSecondPerStock),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: (feed.ticksPerSecondPerStock - rate).abs() < 0.01,
                    onSelected: (_) => feedCtl.setTickRate(rate),
                  ),
              ],
            ),
          ),
          ListTile(
            dense: true,
            leading: Icon(Icons.speed, color: colors.muted),
            title: Text(
              'Measured: ${stats?.ticksPerSecond ?? 0} ticks/s generated, '
              '${stats?.publishesPerSecond ?? 0} updates/s published',
              style: const TextStyle(fontFeatures: tabularFigures),
            ),
            subtitle: const Text('Ticks are conflated per stock and pushed to the UI at ~30 Hz'),
          ),
          SwitchListTile(
            title: const Text('Performance overlay'),
            subtitle: const Text('Show frame timing graphs to verify smoothness'),
            value: perf,
            onChanged: (v) => ref.read(performanceOverlayProvider.notifier).state = v,
          ),

          // --- Appearance ---------------------------------------------------
          const SectionHeader('Appearance'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(value: ThemeMode.system, label: Text('System'), icon: Icon(Icons.brightness_auto)),
                ButtonSegment(value: ThemeMode.light, label: Text('Light'), icon: Icon(Icons.light_mode_outlined)),
                ButtonSegment(value: ThemeMode.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode_outlined)),
              ],
              selected: {themeMode},
              onSelectionChanged: (s) => ref.read(themeModeProvider.notifier).state = s.first,
            ),
          ),

          // --- Data ---------------------------------------------------------
          const SectionHeader('Data'),
          ListTile(
            leading: Icon(Icons.restart_alt, color: colors.loss),
            title: Text('Reset app data', style: TextStyle(color: colors.loss)),
            subtitle: Text('Restore ${Fmt.compactMoney(AppConfig.initialWalletBalance)} funds, clear holdings, orders and watchlists'),
            onTap: () => _confirmReset(context, ref),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset all data?'),
        content: const Text('Holdings, order history and watchlists will be erased. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Theme.of(ctx).colorScheme.error),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(portfolioControllerProvider.notifier).reset();
      ref.read(watchlistControllerProvider.notifier).resetToSeed();
      if (context.mounted) showAppSnack(context, 'App data reset');
    } catch (e) {
      if (context.mounted) showAppSnack(context, 'Reset failed: $e', error: true);
    }
  }
}

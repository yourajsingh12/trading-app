import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../application/market_providers.dart';

/// Thin strip showing feed health and throughput. Rebuilds once per second
/// (stats) — never per tick.
class FeedStatusBar extends ConsumerWidget {
  const FeedStatusBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(feedSettingsProvider);
    final stats = ref.watch(feedStatsProvider).valueOrNull;
    final colors = context.trade;
    final live = settings.isLive;

    final rate = settings.ticksPerSecondPerStock;
    final rateLabel = rate >= 1 ? rate.toStringAsFixed(rate % 1 == 0 ? 0 : 1) : rate.toStringAsFixed(1);

    return Container(
      color: colors.surfaceAlt,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      child: Row(
        children: [
          _LiveDot(live: live),
          const SizedBox(width: 8),
          Text(
            live ? 'LIVE' : 'PAUSED',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: live ? colors.profit : colors.loss,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              live
                  ? '$rateLabel ticks/s per stock · ${stats?.ticksPerSecond ?? 0} ticks/s total'
                  : 'Prices frozen — trading disabled',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: colors.muted, fontFeatures: tabularFigures),
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveDot extends StatefulWidget {
  const _LiveDot({required this.live});
  final bool live;

  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_LiveDot old) {
    super.didUpdateWidget(old);
    _sync();
  }

  /// Pulses while live, unless the OS asks for reduced motion.
  void _sync() {
    final animate = widget.live && !MediaQuery.disableAnimationsOf(context);
    if (animate && !_c.isAnimating) {
      _c.repeat(reverse: true);
    } else if (!animate) {
      _c.value = 1;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.live ? context.trade.profit : context.trade.loss;
    return RepaintBoundary(
      child: FadeTransition(
        opacity: Tween(begin: 0.35, end: 1.0).animate(_c),
        child: Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
      ),
    );
  }
}

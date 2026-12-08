import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/formatting/formatters.dart';
import '../../../shared/widgets/price_flash.dart';
import '../application/market_providers.dart';
import '../domain/quote.dart';
import '../domain/stock.dart';
import 'widgets/feed_status_bar.dart';

/// Feature 2 — a dense, continuously updating overview of all 10 stocks.
class MarketScreen extends ConsumerWidget {
  const MarketScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(feedSettingsProvider.select((s) => s.isLive));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Market'),
        actions: [
          IconButton(
            tooltip: live ? 'Pause feed' : 'Resume feed',
            icon: Icon(live ? Icons.pause_circle_outline : Icons.play_circle_outline),
            onPressed: () => ref.read(feedSettingsProvider.notifier).toggleLive(),
          ),
          IconButton(
            tooltip: 'Feed settings',
            icon: const Icon(Icons.tune),
            onPressed: () => context.go(AppRoutes.profile),
          ),
        ],
      ),
      body: Column(
        children: [
          const FeedStatusBar(),
          const _MarketBreadth(),
          const _TableHeader(),
          const Divider(),
          Expanded(
            child: ListView.separated(
              itemCount: Instruments.all.length,
              separatorBuilder: (_, _) => const Divider(indent: 16, endIndent: 16),
              itemBuilder: (context, i) {
                final stock = Instruments.all[i];
                return _MarketRow(key: ValueKey(stock.symbol), stock: stock);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TableHeader extends StatelessWidget {
  const _TableHeader();

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontSize: 11, color: context.trade.muted, fontWeight: FontWeight.w600, letterSpacing: 0.4);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Row(
        children: [
          Expanded(flex: 5, child: Text('INSTRUMENT', style: style)),
          Expanded(flex: 4, child: Text('LTP', style: style, textAlign: TextAlign.right)),
          Expanded(flex: 4, child: Text('CHG / CHG%', style: style, textAlign: TextAlign.right)),
        ],
      ),
    );
  }
}

/// Advancers vs decliners. Watches every quote, but it's a single tiny
/// widget so its per-tick rebuild is negligible.
class _MarketBreadth extends ConsumerWidget {
  const _MarketBreadth();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var up = 0, down = 0;
    for (final s in Instruments.symbols) {
      final sign = ref.watch(quoteProvider(s).select((q) => q.change.paise.sign));
      if (sign > 0) up++;
      if (sign < 0) down++;
    }
    final total = Instruments.all.length;
    final colors = context.trade;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Advances $up',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: colors.profit, fontWeight: FontWeight.w600)),
              ),
              Expanded(
                child: Text('Unchanged ${total - up - down}',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: colors.muted)),
              ),
              Expanded(
                child: Text('Declines $down',
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: colors.loss, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: SizedBox(
              height: 5,
              child: Row(
                children: [
                  if (up > 0) Expanded(flex: up, child: ColoredBox(color: colors.profit)),
                  if (total - up - down > 0)
                    Expanded(flex: total - up - down, child: ColoredBox(color: colors.divider)),
                  if (down > 0) Expanded(flex: down, child: ColoredBox(color: colors.loss)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MarketRow extends StatelessWidget {
  const _MarketRow({super.key, required this.stock});
  final Stock stock;

  @override
  Widget build(BuildContext context) {
    final colors = context.trade;
    // Static part (symbol / name) is built once; only the Consumer below
    // rebuilds on ticks.
    return InkWell(
      onTap: () => context.push(AppRoutes.ticket(stock.symbol)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Row(
          children: [
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(stock.symbol, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 3),
                  Text(
                    stock.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: colors.muted),
                  ),
                ],
              ),
            ),
            Expanded(flex: 8, child: _LiveColumns(symbol: stock.symbol)),
          ],
        ),
      ),
    );
  }
}

class _LiveColumns extends ConsumerWidget {
  const _LiveColumns({required this.symbol});
  final String symbol;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final q = ref.watch(quoteProvider(symbol));
    final colors = context.trade;
    final changeColor = colors.forSign(q.change.paise.sign);
    final num = TextStyle(fontFeatures: tabularFigures, color: changeColor);

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              PriceFlash(
                sequence: q.sequence,
                direction: q.direction,
                child: Text(
                  Fmt.money(q.ltp, symbol: false),
                  style: num.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 5),
              Padding(
                padding: const EdgeInsets.only(left: 12, right: 6),
                child: _DayRangeBar(quote: q),
              ),
            ],
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(Fmt.signedMoney(q.change), style: num.copyWith(fontSize: 13.5, fontWeight: FontWeight.w500)),
              const SizedBox(height: 3),
              _PercentPill(quote: q),
            ],
          ),
        ),
      ],
    );
  }
}

class _PercentPill extends StatelessWidget {
  const _PercentPill({required this.quote});
  final Quote quote;

  @override
  Widget build(BuildContext context) {
    final color = context.trade.forSign(quote.change.paise.sign);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(4)),
      child: Text(
        Fmt.percent(quote.changePercent),
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: color, fontFeatures: tabularFigures),
      ),
    );
  }
}

/// Where the LTP sits within today's low–high range.
class _DayRangeBar extends StatelessWidget {
  const _DayRangeBar({required this.quote});
  final Quote quote;

  @override
  Widget build(BuildContext context) {
    final colors = context.trade;
    final range = (quote.high - quote.low).paise;
    final pos = range == 0 ? 0.5 : (quote.ltp - quote.low).paise / range;
    return Tooltip(
      message: 'L ${Fmt.money(quote.low)}  ·  H ${Fmt.money(quote.high)}',
      child: SizedBox(
        height: 6,
        child: LayoutBuilder(
          builder: (context, c) {
            final x = (c.maxWidth - 6) * pos;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  top: 2,
                  bottom: 2,
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: colors.divider, borderRadius: BorderRadius.circular(1)),
                  ),
                ),
                Positioned(
                  left: x,
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: colors.forSign(quote.change.paise.sign),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

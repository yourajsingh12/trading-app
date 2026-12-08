import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/formatting/formatters.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/price_flash.dart';
import '../../market/application/market_providers.dart';
import '../../market/presentation/widgets/feed_status_bar.dart';
import '../application/holdings_providers.dart';
import '../application/portfolio_controller.dart';
import '../domain/portfolio.dart';

/// Feature 4 — holdings with live P&L and an aggregate summary.
class HoldingsScreen extends ConsumerWidget {
  const HoldingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(holdingsOrderProvider);
    final symbols = order.symbols;

    return Scaffold(
      appBar: AppBar(title: const Text('Portfolio')),
      body: Column(
        children: [
          const FeedStatusBar(),
          Expanded(
            child: CustomScrollView(
              slivers: [
                const SliverToBoxAdapter(child: _SummaryCard()),
                SliverToBoxAdapter(child: _ListHeader(count: symbols.length)),
                if (symbols.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      icon: Icons.work_outline,
                      title: 'No holdings yet',
                      message: 'Stocks you buy will appear here with live P&L.',
                      action: OutlinedButton.icon(
                        onPressed: () => context.go(AppRoutes.watchlist),
                        icon: const Icon(Icons.bookmarks_outlined),
                        label: const Text('Go to watchlist'),
                      ),
                    ),
                  )
                else
                  SliverList.builder(
                    itemCount: symbols.length,
                    // Keys by symbol so a re-sort moves existing rows instead
                    // of rebuilding them with the wrong data.
                    itemBuilder: (_, i) => HoldingRow(key: ValueKey(symbols[i]), symbol: symbols[i]),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends ConsumerWidget {
  const _SummaryCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(holdingsSummaryProvider);
    final balance = ref.watch(portfolioControllerProvider.select((p) => p.balance));
    final colors = context.trade;
    final pnlColor = colors.forSign(s.pnl.paise.sign);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.divider),
        boxShadow: const [BoxShadow(color: Color(0x0A000000), blurRadius: 12, offset: Offset(0, 4))],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: LabeledValue(label: 'Invested', value: Fmt.money(s.invested))),
              Expanded(
                child: LabeledValue(
                  label: 'Current value',
                  value: Fmt.money(s.currentValue),
                  crossAxisAlignment: CrossAxisAlignment.end,
                ),
              ),
            ],
          ),
          const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider()),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('Total P&L', style: TextStyle(fontSize: 13, color: colors.muted)),
              const SizedBox(width: 12),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    Fmt.signedMoney(s.pnl, symbol: true),
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: pnlColor, fontFeatures: tabularFigures),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  Fmt.percent(s.pnlPercent),
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: pnlColor, fontFeatures: tabularFigures),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(color: colors.surfaceAlt, borderRadius: BorderRadius.circular(8)),
            child: Row(
              children: [
                Icon(Icons.account_balance_wallet_outlined, size: 18, color: colors.muted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Available funds',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: colors.muted)),
                ),
                Text(Fmt.money(balance),
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, fontFeatures: tabularFigures)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ListHeader extends ConsumerWidget {
  const _ListHeader({required this.count});
  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sort = ref.watch(holdingsSortProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
      child: Row(
        children: [
          Text('Holdings ($count)', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          const Spacer(),
          TextButton.icon(
            onPressed: count == 0 ? null : () => _showSortSheet(context, ref),
            icon: Icon(sort.descending ? Icons.arrow_downward : Icons.arrow_upward, size: 16),
            label: Text(sort.field.label),
          ),
        ],
      ),
    );
  }

  void _showSortSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final sort = ref.watch(holdingsSortProvider);
          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Sort holdings', style: Theme.of(ctx).textTheme.titleMedium),
                const SizedBox(height: 8),
                for (final f in HoldingsSortField.values)
                  ListTile(
                    title: Text(f.label),
                    subtitle: Text(
                      f == sort.field ? (sort.descending ? 'High to low · tap to flip' : 'Low to high · tap to flip') : _hint(f),
                      style: TextStyle(fontSize: 12, color: ctx.trade.muted),
                    ),
                    trailing: f == sort.field
                        ? Icon(sort.descending ? Icons.arrow_downward : Icons.arrow_upward,
                            color: Theme.of(ctx).colorScheme.primary)
                        : null,
                    selected: f == sort.field,
                    onTap: () {
                      ref.read(holdingsSortProvider.notifier).state = f == sort.field
                          ? HoldingsSort(f, descending: !sort.descending)
                          : HoldingsSort(f, descending: f != HoldingsSortField.symbol);
                    },
                  ),
                const SizedBox(height: 8),
              ],
            ),
          );
        },
      ),
    );
  }

  static String _hint(HoldingsSortField f) => switch (f) {
        HoldingsSortField.pnl => 'Biggest gainers first',
        HoldingsSortField.symbol => 'A to Z',
        HoldingsSortField.currentValue => 'Largest positions first',
      };
}

/// One holding. Listens only to its own holding and its own quote, so a tick
/// for one stock rebuilds exactly one row.
class HoldingRow extends ConsumerWidget {
  const HoldingRow({super.key, required this.symbol});
  final String symbol;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final h = ref.watch(portfolioControllerProvider.select((p) => p.holdings[symbol]));
    if (h == null) return const SizedBox.shrink(); // just sold; list will update
    final q = ref.watch(quoteProvider(symbol));
    final colors = context.trade;

    final pnl = h.pnl(q.ltp);
    final pnlColor = colors.forSign(pnl.paise.sign);
    final muted = TextStyle(fontSize: 12, color: colors.muted, fontFeatures: tabularFigures);
    final dayColor = colors.forSign(q.change.paise.sign);

    return InkWell(
      onTap: () => context.push(AppRoutes.ticket(symbol, side: OrderSide.sell)),
      child: Container(
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: colors.divider))),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Qty. ${Fmt.quantity(h.quantity)}  ·  Avg. ${Fmt.money(h.averagePrice, symbol: false)}',
                    style: muted,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  Fmt.percent(h.pnlPercent(q.ltp)),
                  style: TextStyle(fontSize: 12, color: pnlColor, fontWeight: FontWeight.w600, fontFeatures: tabularFigures),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text(symbol, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const Spacer(),
                Text(
                  Fmt.signedMoney(pnl),
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: pnlColor, fontFeatures: tabularFigures),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Inv. ${Fmt.money(h.invested, symbol: false)}  ·  Cur. ${Fmt.money(h.currentValue(q.ltp), symbol: false)}',
                    style: muted,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text('LTP ', style: muted),
                PriceFlash(
                  sequence: q.sequence,
                  direction: q.direction,
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  child: Text(
                    Fmt.money(q.ltp, symbol: false),
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: dayColor, fontFeatures: tabularFigures),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

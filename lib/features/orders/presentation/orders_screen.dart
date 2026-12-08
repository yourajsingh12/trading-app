import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/formatting/formatters.dart';
import '../../../shared/widgets/common.dart';
import '../../portfolio/application/portfolio_controller.dart';
import '../../portfolio/domain/portfolio.dart';

/// Executed order history (persisted).
class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(portfolioControllerProvider.select((p) => p.orders));
    return Scaffold(
      appBar: AppBar(title: const Text('Orders')),
      body: orders.isEmpty
          ? const EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No orders yet',
              message: 'Tap any stock in your watchlist or the market to place an order.',
            )
          : ListView.builder(
              itemCount: orders.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) return SectionHeader('Executed (${orders.length})');
                final o = orders[i - 1];
                return _OrderTile(key: ValueKey(o.id), order: o);
              },
            ),
    );
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({super.key, required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final colors = context.trade;
    final sideColor = order.side == OrderSide.buy ? colors.buy : colors.sell;
    final muted = TextStyle(fontSize: 12, color: colors.muted, fontFeatures: tabularFigures);
    return InkWell(
      onTap: () => context.push(AppRoutes.orderConfirmation(order.id)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: colors.divider))),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: sideColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(4)),
                  child: Text(order.side.label,
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: sideColor, letterSpacing: 0.5)),
                ),
                const SizedBox(width: 8),
                Text('${Fmt.quantity(order.quantity)} qty', style: muted),
                const Spacer(),
                Text(Fmt.time(order.timestamp), style: muted),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(order.symbol, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const Spacer(),
                Text(Fmt.money(order.value),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, fontFeatures: tabularFigures)),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(child: Text('NSE · Market', style: muted, maxLines: 1, overflow: TextOverflow.ellipsis)),
                Text('Avg. ${Fmt.money(order.price, symbol: false)}', style: muted),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: colors.profit.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(4)),
                  child: Text('COMPLETE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: colors.profit)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

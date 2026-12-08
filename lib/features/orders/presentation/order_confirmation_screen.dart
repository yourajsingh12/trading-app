import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/formatting/formatters.dart';
import '../../../shared/widgets/common.dart';
import '../../portfolio/application/portfolio_controller.dart';
import '../../portfolio/domain/portfolio.dart';

/// Shown after a successful order (and when tapping an order in history).
/// Looks the order up by id so it survives rebuilds / deep links.
class OrderConfirmationScreen extends ConsumerWidget {
  const OrderConfirmationScreen({super.key, required this.orderId});
  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(portfolioControllerProvider.select((p) => p.orderById(orderId)));
    if (order == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          icon: Icons.receipt_long_outlined,
          title: 'Order not found',
          message: 'This order may have been cleared when app data was reset.',
        ),
      );
    }

    final colors = context.trade;
    final sideColor = order.side == OrderSide.buy ? colors.buy : colors.sell;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        actions: [IconButton(icon: const Icon(Icons.close), onPressed: () => context.pop())],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  const SizedBox(height: 8),
                  Center(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0.4, end: 1),
                      duration: const Duration(milliseconds: 450),
                      curve: Curves.elasticOut,
                      builder: (_, v, child) => Transform.scale(scale: v, child: child),
                      child: Container(
                        width: 84,
                        height: 84,
                        decoration: BoxDecoration(color: colors.profit.withValues(alpha: 0.12), shape: BoxShape.circle),
                        child: Icon(Icons.check_rounded, size: 48, color: colors.profit),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Center(
                    child: Text('Order executed',
                        style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(text: order.side.label, style: TextStyle(color: sideColor, fontWeight: FontWeight.w700)),
                        TextSpan(text: '  ${Fmt.quantity(order.quantity)} × ${order.symbol}'),
                      ]),
                      style: const TextStyle(fontSize: 15),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: colors.divider),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        _row(context, 'Executed price', Fmt.money(order.price)),
                        _row(context, 'Quantity', Fmt.quantity(order.quantity)),
                        _row(context, 'Order value', Fmt.money(order.value), bold: true),
                        _row(context, order.side == OrderSide.buy ? 'Debited from funds' : 'Credited to funds',
                            '${order.side == OrderSide.buy ? '-' : '+'}${Fmt.money(order.value)}',
                            color: order.side == OrderSide.buy ? colors.loss : colors.profit),
                        _row(context, 'Available funds', Fmt.money(order.balanceAfter)),
                        _row(context, 'Time', Fmt.dateTime(order.timestamp)),
                        _row(context, 'Order ID', order.id, last: true),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                      onPressed: () => context.go(AppRoutes.portfolio),
                      child: const Text('View portfolio'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(onPressed: () => context.pop(), child: const Text('Done')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, String label, String value,
      {bool bold = false, bool last = false, Color? color}) {
    final colors = context.trade;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: colors.divider)),
      ),
      child: Row(
        children: [
          Text(label, style: TextStyle(fontSize: 13.5, color: colors.muted)),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: bold ? 16 : 14,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                color: color,
                fontFeatures: tabularFigures,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

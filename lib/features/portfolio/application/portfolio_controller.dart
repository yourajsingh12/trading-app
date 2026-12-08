import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../market/application/market_providers.dart';
import '../../market/data/market_data_feed.dart';
import '../data/portfolio_repository.dart';
import '../domain/order_rules.dart';
import '../domain/portfolio.dart';

sealed class OrderResult {
  const OrderResult();
}

class OrderPlaced extends OrderResult {
  const OrderPlaced(this.order);
  final Order order;
}

class OrderRejected extends OrderResult {
  const OrderRejected(this.error);
  final OrderError error;
}

final portfolioControllerProvider =
    NotifierProvider<PortfolioController, Portfolio>(PortfolioController.new);

/// Owns the wallet, holdings and order book.
class PortfolioController extends Notifier<Portfolio> {
  bool _placing = false;
  int _seq = 0;

  @override
  Portfolio build() => ref.watch(portfolioRepositoryProvider).load();

  /// Places a market order at the LTP *at this instant*.
  ///
  /// Flow: parse → read live price from the feed → validate → compute new
  /// portfolio → persist → publish state. State is only updated after the
  /// write succeeds, so the UI never shows a trade that wasn't saved.
  Future<OrderResult> placeMarketOrder({
    required String symbol,
    required OrderSide side,
    required String rawQuantity,
  }) async {
    if (_placing) return const OrderRejected(OrderInProgress());

    final parsed = OrderRules.parseQuantity(rawQuantity);
    if (parsed.error != null) return OrderRejected(parsed.error!);
    final quantity = parsed.quantity!;

    final feed = ref.read(marketDataFeedProvider);
    if (feed.status != FeedStatus.live) return const OrderRejected(MarketUnavailable());

    // Snapshot the price exactly once; this is the execution price.
    final price = feed.latest(symbol).ltp;

    final error = OrderRules.validate(
      side: side,
      quantity: quantity,
      price: price,
      portfolio: state,
      symbol: symbol,
    );
    if (error != null) return OrderRejected(error);

    final now = DateTime.now();
    final result = OrderRules.execute(
      state,
      id: 'ORD${now.millisecondsSinceEpoch}${(_seq++ % 100).toString().padLeft(2, '0')}',
      symbol: symbol,
      side: side,
      quantity: quantity,
      price: price,
      timestamp: now,
    );

    _placing = true;
    try {
      await ref.read(portfolioRepositoryProvider).save(result.portfolio);
      state = result.portfolio;
      return OrderPlaced(result.order);
    } catch (e, st) {
      debugPrint('Order persistence failed: $e\n$st');
      return const OrderRejected(OrderSaveFailed());
    } finally {
      _placing = false;
    }
  }

  /// Wipes holdings/orders and restores the starting balance.
  Future<void> reset() async {
    final fresh = Portfolio.initial(AppConfig.initialWalletBalance);
    await ref.read(portfolioRepositoryProvider).save(fresh);
    state = fresh;
  }
}

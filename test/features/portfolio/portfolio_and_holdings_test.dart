import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/config/app_config.dart';
import 'package:trading_app/core/money/money.dart';
import 'package:trading_app/core/persistence/key_value_store.dart';
import 'package:trading_app/features/market/application/market_providers.dart';
import 'package:trading_app/features/market/data/market_data_feed.dart';
import 'package:trading_app/features/portfolio/application/holdings_providers.dart';
import 'package:trading_app/features/portfolio/application/portfolio_controller.dart';
import 'package:trading_app/features/portfolio/domain/order_rules.dart';
import 'package:trading_app/features/portfolio/domain/portfolio.dart';

import '../../helpers/fake_feed.dart';

void main() {
  late InMemoryStore store;
  late FakeFeed feed;

  ProviderContainer makeContainer() {
    final c = ProviderContainer(overrides: [
      keyValueStoreProvider.overrideWithValue(store),
      marketDataFeedProvider.overrideWithValue(feed),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  setUp(() {
    store = InMemoryStore();
    feed = FakeFeed(prices: {'TCS': '4000.00', 'INFY': '1500.00', 'ITC': '450.00'});
  });

  Future<OrderResult> place(ProviderContainer c, String symbol, OrderSide side, String qty) =>
      c.read(portfolioControllerProvider.notifier).placeMarketOrder(symbol: symbol, side: side, rawQuantity: qty);

  group('PortfolioController', () {
    test('executes at the LTP at submit time and persists across restart', () async {
      final c = makeContainer();
      feed.setPrice('TCS', '4001.35'); // moves just before submit
      final r = await place(c, 'TCS', OrderSide.buy, '3');
      expect(r, isA<OrderPlaced>());
      final order = (r as OrderPlaced).order;
      expect(order.price, Money.parse('4001.35'));
      expect(c.read(portfolioControllerProvider).balance,
          AppConfig.initialWalletBalance - Money.parse('12004.05'));

      final restored = makeContainer().read(portfolioControllerProvider);
      expect(restored.balance, AppConfig.initialWalletBalance - Money.parse('12004.05'));
      expect(restored.holdings['TCS']!.quantity, 3);
      expect(restored.orders.single.id, order.id);
    });

    test('rejects insufficient funds, overselling, bad qty and paused feed', () async {
      final c = makeContainer();
      expect(((await place(c, 'TCS', OrderSide.buy, '1000')) as OrderRejected).error, isA<InsufficientFunds>());
      expect(((await place(c, 'TCS', OrderSide.sell, '1')) as OrderRejected).error, isA<InsufficientHoldings>());
      expect(((await place(c, 'TCS', OrderSide.buy, '1.5')) as OrderRejected).error, isA<InvalidQuantity>());
      expect(((await place(c, 'TCS', OrderSide.buy, '-1')) as OrderRejected).error, isA<InvalidQuantity>());
      expect(((await place(c, 'TCS', OrderSide.buy, '0')) as OrderRejected).error, isA<InvalidQuantity>());

      feed.pause();
      expect(((await place(c, 'TCS', OrderSide.buy, '1')) as OrderRejected).error, isA<MarketUnavailable>());
      expect(feed.status, FeedStatus.paused);

      // Nothing changed.
      expect(c.read(portfolioControllerProvider).balance, AppConfig.initialWalletBalance);
      expect(c.read(portfolioControllerProvider).orders, isEmpty);
    });

    test('a failed write leaves state untouched', () async {
      store = _FailingStore();
      final c = makeContainer();
      final r = await place(c, 'ITC', OrderSide.buy, '1');
      expect((r as OrderRejected).error, isA<OrderSaveFailed>());
      expect(c.read(portfolioControllerProvider).holdings, isEmpty);
      expect(c.read(portfolioControllerProvider).balance, AppConfig.initialWalletBalance);
    });
  });

  group('Holdings', () {
    test('default sort is P&L descending and re-sorts live as prices cross', () async {
      final c = makeContainer();
      await place(c, 'TCS', OrderSide.buy, '1'); // @4000
      await place(c, 'INFY', OrderSide.buy, '1'); // @1500

      final orders = <List<String>>[];
      c.listen(holdingsOrderProvider, (_, next) => orders.add(next.symbols), fireImmediately: true);

      feed.setPrice('TCS', '4010.00'); // TCS +10, INFY 0
      expect(c.read(holdingsOrderProvider).symbols, ['TCS', 'INFY']);

      final notificationsBefore = orders.length;
      feed.setPrice('TCS', '4011.00'); // still on top: order unchanged
      expect(orders.length, notificationsBefore, reason: 'no rebuild when order is unchanged');

      feed.setPrice('INFY', '1520.00'); // INFY +20 crosses above TCS +11
      expect(c.read(holdingsOrderProvider).symbols, ['INFY', 'TCS']);

      c.read(holdingsSortProvider.notifier).state = const HoldingsSort(HoldingsSortField.symbol, descending: false);
      expect(c.read(holdingsOrderProvider).symbols, ['INFY', 'TCS']);
      c.read(holdingsSortProvider.notifier).state =
          const HoldingsSort(HoldingsSortField.currentValue, descending: true);
      expect(c.read(holdingsOrderProvider).symbols, ['TCS', 'INFY']);
    });

    test('summary always equals the sum of the rows', () async {
      final c = makeContainer();
      await place(c, 'TCS', OrderSide.buy, '3');
      await place(c, 'ITC', OrderSide.buy, '7');
      await place(c, 'INFY', OrderSide.buy, '2');

      for (final prices in [
        {'TCS': '3987.15', 'ITC': '451.05', 'INFY': '1499.95'},
        {'TCS': '4020.40', 'ITC': '449.10', 'INFY': '1510.35'},
      ]) {
        prices.forEach(feed.setPrice);
        final summary = c.read(holdingsSummaryProvider);
        final p = c.read(portfolioControllerProvider);
        var rowsPnl = Money.zero;
        var rowsValue = Money.zero;
        for (final h in p.holdings.values) {
          final ltp = c.read(quoteProvider(h.symbol)).ltp;
          rowsPnl += h.pnl(ltp);
          rowsValue += h.currentValue(ltp);
        }
        expect(summary.pnl, rowsPnl);
        expect(summary.currentValue, rowsValue);
      }
    });

    test('selling to zero removes the row', () async {
      final c = makeContainer();
      await place(c, 'ITC', OrderSide.buy, '5');
      await place(c, 'ITC', OrderSide.sell, '5');
      expect(c.read(holdingsOrderProvider).symbols, isEmpty);
    });
  });

  test('quote subscription is cancelled when nobody listens (autoDispose)', () async {
    final c = makeContainer();
    final sub = c.listen(quoteProvider('SBIN'), (_, _) {});
    expect(feed.listenerCount('SBIN'), 1);
    sub.close();
    await Future<void>.delayed(Duration.zero); // let autoDispose run
    expect(feed.listenerCount('SBIN'), 0);
  });
}

class _FailingStore extends InMemoryStore {
  @override
  Future<void> writeString(String key, String value) async => throw StorageException('disk full');
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/app/app.dart';
import 'package:trading_app/core/persistence/key_value_store.dart';
import 'package:trading_app/features/market/application/market_providers.dart';
import 'package:trading_app/features/portfolio/application/portfolio_controller.dart';
import 'package:trading_app/features/portfolio/domain/portfolio.dart';

import '../helpers/fake_feed.dart';

void main() {
  late FakeFeed feed;
  late InMemoryStore store;

  Future<ProviderContainer> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    // Reduced motion: stops the infinite "LIVE" pulse so pumpAndSettle settles.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        marketDataFeedProvider.overrideWithValue(feed),
      ],
      child: const TradingApp(),
    ));
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(TradingApp)));
  }

  setUp(() {
    feed = FakeFeed(prices: {'RELIANCE': '3000.00'});
    store = InMemoryStore();
  });

  testWidgets('watchlist row updates in place and opens a pre-filled ticket', (tester) async {
    await pumpApp(tester);
    expect(find.text('RELIANCE'), findsOneWidget);
    expect(find.text('3,000.00'), findsOneWidget);

    feed.setPrice('RELIANCE', '3012.35');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600)); // let flash finish
    expect(find.text('3,012.35'), findsOneWidget);

    await tester.tap(find.text('RELIANCE'));
    await tester.pumpAndSettle();
    expect(find.text('BUY RELIANCE'), findsOneWidget);
  });

  testWidgets('ticket blocks invalid input inline and places a valid buy', (tester) async {
    final container = await pumpApp(tester);
    await tester.tap(find.text('RELIANCE'));
    await tester.pumpAndSettle();

    final qty = find.byKey(const Key('qty-field'));
    final submit = find.byKey(const Key('submit-order'));
    FilledButton button() => tester.widget<FilledButton>(submit);

    await tester.enterText(qty, '1.5');
    await tester.pump();
    expect(find.text('Quantity must be a whole number of shares'), findsOneWidget);
    expect(button().onPressed, isNull);

    await tester.enterText(qty, '1000'); // ₹30 L > ₹10 L balance
    await tester.pump();
    expect(find.textContaining('Insufficient funds'), findsOneWidget);
    expect(button().onPressed, isNull);

    await tester.enterText(qty, '2');
    await tester.pump();
    expect(find.text('₹6,000.00'), findsWidgets); // live projected value
    feed.setPrice('RELIANCE', '3001.00');
    await tester.pump();
    expect(find.text('₹6,002.00'), findsWidgets); // updates with the tick

    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Order executed'), findsOneWidget);
    final p = container.read(portfolioControllerProvider);
    expect(p.holdings['RELIANCE']!.quantity, 2);
  });

  testWidgets('every tab renders without layout errors (with holdings)', (tester) async {
    final container = await pumpApp(tester);
    final ctl = container.read(portfolioControllerProvider.notifier);
    for (final s in ['RELIANCE', 'TCS', 'BHARTIARTL', 'ICICIBANK']) {
      await tester.runAsync(() => ctl.placeMarketOrder(symbol: s, side: OrderSide.buy, rawQuantity: '12'));
    }
    for (final tab in ['Market', 'Portfolio', 'Orders', 'Profile', 'Watchlist']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      feed.setPrice('TCS', '3990.00');
      await tester.pump(const Duration(milliseconds: 600));
    }
    await tester.tap(find.text('Portfolio').last);
    await tester.pumpAndSettle();
    expect(find.text('Holdings (4)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty watchlist shows an empty state', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Watchlist options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New watchlist'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Empty one');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('"Empty one" is empty'), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/market/presentation/market_screen.dart';
import '../features/orders/presentation/order_confirmation_screen.dart';
import '../features/orders/presentation/order_ticket_screen.dart';
import '../features/orders/presentation/orders_screen.dart';
import '../features/portfolio/domain/portfolio.dart';
import '../features/portfolio/presentation/holdings_screen.dart';
import '../features/settings/presentation/profile_screen.dart';
import '../features/watchlist/presentation/watchlist_screen.dart';
import 'shell.dart';

abstract final class AppRoutes {
  static const watchlist = '/watchlist';
  static const market = '/market';
  static const portfolio = '/portfolio';
  static const orders = '/orders';
  static const profile = '/profile';

  static String ticket(String symbol, {OrderSide side = OrderSide.buy}) =>
      '/ticket/${Uri.encodeComponent(symbol)}?side=${side.name}';

  static String orderConfirmation(String orderId) => '/order/${Uri.encodeComponent(orderId)}';
}

final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    navigatorKey: _rootKey,
    initialLocation: AppRoutes.watchlist,
    routes: [
      // Bottom-nav tabs. IndexedStack keeps each tab's scroll position.
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell: shell),
        branches: [
          _branch(AppRoutes.watchlist, const WatchlistScreen()),
          _branch(AppRoutes.market, const MarketScreen()),
          _branch(AppRoutes.portfolio, const HoldingsScreen()),
          _branch(AppRoutes.orders, const OrdersScreen()),
          _branch(AppRoutes.profile, const ProfileScreen()),
        ],
      ),
      // Full-screen flows above the tabs.
      GoRoute(
        path: '/ticket/:symbol',
        parentNavigatorKey: _rootKey,
        pageBuilder: (_, state) => MaterialPage(
          fullscreenDialog: true,
          child: OrderTicketScreen(
            symbol: state.pathParameters['symbol']!.toUpperCase(),
            initialSide: state.uri.queryParameters['side'] == 'sell' ? OrderSide.sell : OrderSide.buy,
          ),
        ),
      ),
      GoRoute(
        path: '/order/:id',
        parentNavigatorKey: _rootKey,
        builder: (_, state) => OrderConfirmationScreen(orderId: state.pathParameters['id']!),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

StatefulShellBranch _branch(String path, Widget screen) => StatefulShellBranch(
      routes: [GoRoute(path: path, pageBuilder: (_, _) => NoTransitionPage(child: screen))],
    );

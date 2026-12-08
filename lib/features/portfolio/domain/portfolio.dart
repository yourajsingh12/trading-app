import 'package:flutter/foundation.dart';

import '../../../core/money/money.dart';
import '../../market/domain/stock.dart';

enum OrderSide {
  buy,
  sell;

  String get label => this == buy ? 'BUY' : 'SELL';
}

/// A position in one stock.
///
/// We store the exact total [invested] amount rather than an average price.
/// Average price is *derived* (`invested / quantity`) and only rounded for
/// display, so repeated buys at different prices never accumulate rounding
/// error in cost basis or P&L.
@immutable
class Holding {
  const Holding({required this.symbol, required this.quantity, required this.invested});

  final String symbol;
  final int quantity;
  final Money invested;

  /// Average buy price, rounded to the nearest paisa for display.
  Money get averagePrice => invested.dividedBy(quantity);

  Money currentValue(Money ltp) => ltp.times(quantity);
  Money pnl(Money ltp) => currentValue(ltp) - invested;
  BasisPoints pnlPercent(Money ltp) => pnl(ltp).percentOf(invested);

  Map<String, dynamic> toJson() => {'symbol': symbol, 'qty': quantity, 'invested': invested.toJson()};

  factory Holding.fromJson(Map<String, dynamic> j) => Holding(
        symbol: j['symbol'] as String,
        quantity: (j['qty'] as num).toInt(),
        invested: Money.fromJson(j['invested']),
      );

  @override
  bool operator ==(Object other) =>
      other is Holding && other.symbol == symbol && other.quantity == quantity && other.invested == invested;

  @override
  int get hashCode => Object.hash(symbol, quantity, invested);
}

/// An executed (simulated) market order.
@immutable
class Order {
  const Order({
    required this.id,
    required this.symbol,
    required this.side,
    required this.quantity,
    required this.price,
    required this.timestamp,
    required this.balanceAfter,
  });

  final String id;
  final String symbol;
  final OrderSide side;
  final int quantity;

  /// Execution price = LTP at the instant of submission.
  final Money price;
  final DateTime timestamp;

  /// Wallet balance immediately after this order settled.
  final Money balanceAfter;

  Money get value => price.times(quantity);

  Map<String, dynamic> toJson() => {
        'id': id,
        'symbol': symbol,
        'side': side.name,
        'qty': quantity,
        'price': price.toJson(),
        'ts': timestamp.toIso8601String(),
        'balanceAfter': balanceAfter.toJson(),
      };

  factory Order.fromJson(Map<String, dynamic> j) => Order(
        id: j['id'] as String,
        symbol: j['symbol'] as String,
        side: OrderSide.values.byName(j['side'] as String),
        quantity: (j['qty'] as num).toInt(),
        price: Money.fromJson(j['price']),
        timestamp: DateTime.parse(j['ts'] as String),
        balanceAfter: Money.fromJson(j['balanceAfter']),
      );
}

/// Wallet + holdings + order history. Persisted as one document so a trade
/// is saved atomically.
@immutable
class Portfolio {
  const Portfolio({required this.balance, required this.holdings, required this.orders});

  factory Portfolio.initial(Money balance) =>
      Portfolio(balance: balance, holdings: const {}, orders: const []);

  final Money balance;

  /// Keyed by symbol. Only positions with quantity > 0 are kept.
  final Map<String, Holding> holdings;

  /// Newest first.
  final List<Order> orders;

  int heldQuantity(String symbol) => holdings[symbol]?.quantity ?? 0;

  Order? orderById(String id) {
    for (final o in orders) {
      if (o.id == id) return o;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'version': 1,
        'balance': balance.toJson(),
        'holdings': [for (final h in holdings.values) h.toJson()],
        'orders': [for (final o in orders) o.toJson()],
      };

  factory Portfolio.fromJson(Map<String, dynamic> j) {
    final holdings = <String, Holding>{};
    for (final raw in (j['holdings'] as List? ?? const [])) {
      final h = Holding.fromJson(raw as Map<String, dynamic>);
      // Skip anything invalid rather than poisoning the whole portfolio.
      if (h.quantity > 0 && !h.invested.isNegative && Instruments.isKnown(h.symbol)) {
        holdings[h.symbol] = h;
      }
    }
    return Portfolio(
      balance: Money.fromJson(j['balance']),
      holdings: Map.unmodifiable(holdings),
      orders: List.unmodifiable([
        for (final o in (j['orders'] as List? ?? const [])) Order.fromJson(o as Map<String, dynamic>),
      ]),
    );
  }
}

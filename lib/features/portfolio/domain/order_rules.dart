import '../../../core/config/app_config.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/money/money.dart';
import 'portfolio.dart';

/// Every reason an order can be refused. Messages are user-facing.
sealed class OrderError {
  const OrderError();
  String get message;
}

class EmptyQuantity extends OrderError {
  const EmptyQuantity();
  @override
  String get message => 'Enter a quantity';
}

class InvalidQuantity extends OrderError {
  const InvalidQuantity(this.message);
  @override
  final String message;
}

class InsufficientFunds extends OrderError {
  const InsufficientFunds({required this.required, required this.available});
  final Money required;
  final Money available;
  @override
  String get message =>
      'Insufficient funds. Required ${Fmt.money(required)}, available ${Fmt.money(available)} '
      '(short by ${Fmt.money(required - available)})';
}

class InsufficientHoldings extends OrderError {
  const InsufficientHoldings({required this.requested, required this.held});
  final int requested;
  final int held;
  @override
  String get message => held == 0
      ? "You don't hold any shares of this stock to sell"
      : 'You can sell at most ${Fmt.quantity(held)} share${held == 1 ? '' : 's'} (you hold $held)';
}

class MarketUnavailable extends OrderError {
  const MarketUnavailable();
  @override
  String get message => 'Live prices are paused. Resume the market feed to place orders.';
}

class OrderSaveFailed extends OrderError {
  const OrderSaveFailed();
  @override
  String get message => 'Could not save the order. Nothing was charged — please try again.';
}

class OrderInProgress extends OrderError {
  const OrderInProgress();
  @override
  String get message => 'Another order is being placed';
}

/// Pure, side-effect-free order rules. Used by the ticket for inline
/// validation as the user types, and again authoritatively at submission.
abstract final class OrderRules {
  /// Parses raw user input into a share count.
  ///
  /// Rejects empty, non-numeric, fractional (`1.5`), negative, zero and
  /// absurdly large quantities with specific messages.
  static ({int? quantity, OrderError? error}) parseQuantity(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return (quantity: null, error: const EmptyQuantity());
    if (RegExp(r'^-').hasMatch(s)) {
      return (quantity: null, error: const InvalidQuantity('Quantity cannot be negative'));
    }
    if (RegExp(r'^\d*\.\d*$').hasMatch(s)) {
      // "1.0" is still fractional input; shares trade in whole units only.
      return (quantity: null, error: const InvalidQuantity('Quantity must be a whole number of shares'));
    }
    if (!RegExp(r'^\d+$').hasMatch(s)) {
      return (quantity: null, error: const InvalidQuantity('Enter a valid number'));
    }
    // Guard before int.parse so a 30-digit paste can't overflow.
    if (s.replaceFirst(RegExp(r'^0+'), '').length > 9) {
      return (quantity: null, error: const InvalidQuantity('Max ${AppConfig.maxOrderQuantity} shares per order'));
    }
    final q = int.parse(s);
    if (q == 0) return (quantity: null, error: const InvalidQuantity('Quantity must be at least 1'));
    if (q > AppConfig.maxOrderQuantity) {
      return (quantity: null, error: const InvalidQuantity('Max ${AppConfig.maxOrderQuantity} shares per order'));
    }
    return (quantity: q, error: null);
  }

  /// Validates an order against the portfolio at a given price.
  static OrderError? validate({
    required OrderSide side,
    required int quantity,
    required Money price,
    required Portfolio portfolio,
    required String symbol,
  }) {
    if (quantity <= 0) return const InvalidQuantity('Quantity must be at least 1');
    switch (side) {
      case OrderSide.buy:
        final value = price.times(quantity);
        if (value > portfolio.balance) {
          return InsufficientFunds(required: value, available: portfolio.balance);
        }
      case OrderSide.sell:
        final held = portfolio.heldQuantity(symbol);
        if (quantity > held) return InsufficientHoldings(requested: quantity, held: held);
    }
    return null;
  }

  /// Executes an order that has passed [validate] and returns the resulting
  /// portfolio plus the recorded order. Throws [StateError] if invariants
  /// would be violated (defence in depth — callers validate first).
  static ({Portfolio portfolio, Order order}) execute(
    Portfolio p, {
    required String id,
    required String symbol,
    required OrderSide side,
    required int quantity,
    required Money price,
    required DateTime timestamp,
  }) {
    final value = price.times(quantity);
    final holdings = Map<String, Holding>.of(p.holdings);
    final existing = holdings[symbol];
    final Money balance;

    switch (side) {
      case OrderSide.buy:
        balance = p.balance - value;
        holdings[symbol] = Holding(
          symbol: symbol,
          quantity: (existing?.quantity ?? 0) + quantity,
          invested: (existing?.invested ?? Money.zero) + value,
        );
      case OrderSide.sell:
        if (existing == null || existing.quantity < quantity) {
          throw StateError('Sell of $quantity $symbol exceeds holding');
        }
        balance = p.balance + value;
        final remaining = existing.quantity - quantity;
        if (remaining == 0) {
          holdings.remove(symbol);
        } else {
          // Selling doesn't change average cost: scale cost basis pro rata.
          holdings[symbol] = Holding(
            symbol: symbol,
            quantity: remaining,
            invested: existing.invested.scaled(remaining, existing.quantity),
          );
        }
    }
    if (balance.isNegative) throw StateError('Order would make balance negative');

    final order = Order(
      id: id,
      symbol: symbol,
      side: side,
      quantity: quantity,
      price: price,
      timestamp: timestamp,
      balanceAfter: balance,
    );
    return (
      portfolio: Portfolio(
        balance: balance,
        holdings: Map.unmodifiable(holdings),
        orders: List.unmodifiable([order, ...p.orders]),
      ),
      order: order,
    );
  }
}

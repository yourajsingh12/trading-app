import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/money/money.dart';
import 'package:trading_app/features/portfolio/domain/order_rules.dart';
import 'package:trading_app/features/portfolio/domain/portfolio.dart';

void main() {
  group('parseQuantity', () {
    void rejects(String input, String reasonContains) {
      final r = OrderRules.parseQuantity(input);
      expect(r.quantity, isNull, reason: input);
      expect(r.error!.message.toLowerCase(), contains(reasonContains), reason: input);
    }

    test('accepts positive whole numbers', () {
      expect(OrderRules.parseQuantity('10').quantity, 10);
      expect(OrderRules.parseQuantity(' 007 ').quantity, 7);
    });

    test('rejects empty, zero, negative, fractional, garbage, too large', () {
      expect(OrderRules.parseQuantity('').error, isA<EmptyQuantity>());
      rejects('0', 'at least 1');
      rejects('-5', 'negative');
      rejects('1.5', 'whole number');
      rejects('2.0', 'whole number');
      rejects('.5', 'whole number');
      rejects('1-2', 'valid number');
      rejects('100001', 'max');
      rejects('99999999999999999999999', 'max');
    });
  });

  group('validate / execute', () {
    final start = Portfolio.initial(Money.rupees(10000));

    test('blocks buys that exceed the balance', () {
      final err = OrderRules.validate(
        side: OrderSide.buy,
        quantity: 5,
        price: Money.parse('2000.05'),
        portfolio: start,
        symbol: 'TCS',
      );
      expect(err, isA<InsufficientFunds>());
      expect((err as InsufficientFunds).required, Money.parse('10000.25'));
    });

    test('allows a buy of exactly the balance', () {
      expect(
        OrderRules.validate(side: OrderSide.buy, quantity: 4, price: Money.rupees(2500), portfolio: start, symbol: 'TCS'),
        isNull,
      );
    });

    test('blocks selling more than held (and selling with no holding)', () {
      expect(
        OrderRules.validate(side: OrderSide.sell, quantity: 1, price: Money.rupees(1), portfolio: start, symbol: 'TCS'),
        isA<InsufficientHoldings>(),
      );
    });

    test('buy creates holding, second buy updates qty and average exactly', () {
      var p = start;
      p = OrderRules.execute(p, id: '1', symbol: 'ITC', side: OrderSide.buy, quantity: 3,
              price: Money.parse('468.25'), timestamp: DateTime(2026))
          .portfolio;
      expect(p.balance, Money.rupees(10000) - Money.parse('1404.75'));
      expect(p.holdings['ITC']!.quantity, 3);
      expect(p.holdings['ITC']!.averagePrice, Money.parse('468.25'));

      p = OrderRules.execute(p, id: '2', symbol: 'ITC', side: OrderSide.buy, quantity: 4,
              price: Money.parse('470.10'), timestamp: DateTime(2026))
          .portfolio;
      final h = p.holdings['ITC']!;
      expect(h.quantity, 7);
      // invested = 1404.75 + 1880.40 = 3285.15 exactly; avg = 469.307.. -> 469.31
      expect(h.invested, Money.parse('3285.15'));
      expect(h.averagePrice, Money.parse('469.31'));
      expect(p.balance, Money.rupees(10000) - Money.parse('3285.15'));
      expect(p.orders.map((o) => o.id), ['2', '1']);
    });

    test('partial sell keeps average cost; full sell removes holding', () {
      var p = OrderRules.execute(start, id: '1', symbol: 'SBIN', side: OrderSide.buy, quantity: 3,
              price: Money.parse('812.70'), timestamp: DateTime(2026))
          .portfolio;
      final avg = p.holdings['SBIN']!.averagePrice;

      final r = OrderRules.execute(p, id: '2', symbol: 'SBIN', side: OrderSide.sell, quantity: 1,
          price: Money.parse('820.00'), timestamp: DateTime(2026));
      p = r.portfolio;
      expect(p.holdings['SBIN']!.quantity, 2);
      expect(p.holdings['SBIN']!.averagePrice, avg);
      expect(r.order.balanceAfter, p.balance);

      p = OrderRules.execute(p, id: '3', symbol: 'SBIN', side: OrderSide.sell, quantity: 2,
              price: Money.parse('800.00'), timestamp: DateTime(2026))
          .portfolio;
      expect(p.holdings.containsKey('SBIN'), isFalse);
      // 10000 - 2438.10 + 820 + 1600 = 9981.90
      expect(p.balance, Money.parse('9981.90'));
    });

    test('execute refuses to oversell even if validation was skipped', () {
      expect(
        () => OrderRules.execute(start, id: 'x', symbol: 'LT', side: OrderSide.sell, quantity: 1,
            price: Money.rupees(1), timestamp: DateTime(2026)),
        throwsStateError,
      );
    });

    test('portfolio survives a JSON round trip', () {
      final p = OrderRules.execute(start, id: '1', symbol: 'INFY', side: OrderSide.buy, quantity: 2,
              price: Money.parse('1876.90'), timestamp: DateTime(2026, 1, 2, 3, 4, 5))
          .portfolio;
      final restored = Portfolio.fromJson(p.toJson());
      expect(restored.balance, p.balance);
      expect(restored.holdings, p.holdings);
      expect(restored.orders.single.price, Money.parse('1876.90'));
      expect(restored.orders.single.timestamp, DateTime(2026, 1, 2, 3, 4, 5));
    });
  });
}

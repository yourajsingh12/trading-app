import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/formatting/formatters.dart';
import 'package:trading_app/core/money/money.dart';

void main() {
  group('Money', () {
    test('parses decimal strings exactly', () {
      expect(Money.parse('2450').paise, 245000);
      expect(Money.parse('2450.5').paise, 245050);
      expect(Money.parse('2450.05').paise, 245005);
      expect(Money.parse('-12.30').paise, -1230);
      expect(() => Money.parse('1.234'), throwsFormatException);
      expect(() => Money.parse('abc'), throwsFormatException);
    });

    test('has no floating point drift (0.1 + 0.2 == 0.3)', () {
      expect(Money.parse('0.10') + Money.parse('0.20'), Money.parse('0.30'));
      var sum = Money.zero;
      for (var i = 0; i < 1000; i++) {
        sum += Money.parse('0.10');
      }
      expect(sum, Money.parse('100.00'));
    });

    test('times / dividedBy / scaled', () {
      expect(Money.parse('2948.65').times(7), Money.parse('20640.55'));
      // 10.00 / 3 = 3.333.. -> 3.33 ; 20.00 / 3 = 6.666.. -> 6.67
      expect(Money.parse('10').dividedBy(3), Money.parse('3.33'));
      expect(Money.parse('20').dividedBy(3), Money.parse('6.67'));
      expect(Money.parse('-20').dividedBy(3), Money.parse('-6.67'));
      // Large values don't overflow thanks to BigInt intermediates.
      final big = Money.rupees(9000000000000); // ₹9 lakh crore
      expect(big.scaled(999999, 1000000).paise, 899999100000000);
    });

    test('percentOf returns basis points rounded half away from zero', () {
      expect(Money.parse('5').percentOf(Money.parse('100')).value, 500); // 5.00%
      expect(Money.parse('1').percentOf(Money.parse('3')).value, 3333); // 33.33%
      expect(Money.parse('-2').percentOf(Money.parse('3')).value, -6667);
      expect(Money.parse('5').percentOf(Money.zero).value, 0);
    });
  });

  group('Fmt', () {
    test('Indian digit grouping', () {
      expect(Fmt.money(Money.parse('1234567.8')), '₹12,34,567.80');
      expect(Fmt.money(Money.parse('999.99')), '₹999.99');
      expect(Fmt.money(Money.parse('-100000')), '-₹1,00,000.00');
      expect(Fmt.money(Money.parse('12.5'), symbol: false), '12.50');
      expect(Fmt.quantity(1000000), '10,00,000');
    });

    test('signed values and percents', () {
      expect(Fmt.signedMoney(Money.parse('12.35')), '+12.35');
      expect(Fmt.signedMoney(Money.parse('-4.1')), '-4.10');
      expect(Fmt.signedMoney(Money.zero), '0.00');
      expect(Fmt.percent(const BasisPoints(51)), '+0.51%');
      expect(Fmt.percent(const BasisPoints(-120)), '-1.20%');
      expect(Fmt.percent(const BasisPoints(-5)), '-0.05%');
    });

    test('compact money', () {
      expect(Fmt.compactMoney(Money.rupees(1000000)), '₹10.0L');
      expect(Fmt.compactMoney(Money.rupees(25000000)), '₹2.5Cr');
    });
  });
}

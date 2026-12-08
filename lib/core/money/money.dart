import 'package:flutter/foundation.dart';

/// An exact monetary amount in Indian Rupees, stored as an integer number of
/// paise (1 ₹ = 100 paise).
///
/// Floating point is never used for money in this app: `0.1 + 0.2 != 0.3` in
/// IEEE-754, and that kind of drift is unacceptable in balances and P&L. All
/// arithmetic is integer arithmetic; division (which is the only lossy
/// operation) is explicit and uses half-up rounding away from zero.
@immutable
class Money implements Comparable<Money> {
  const Money.paise(this.paise);

  /// Whole rupees, e.g. `Money.rupees(2450)` == ₹2,450.00.
  const Money.rupees(int rupees) : paise = rupees * 100;

  static const Money zero = Money.paise(0);

  /// Parses a plain decimal string such as `"2450"`, `"2450.5"` or
  /// `"-12.05"`. Throws [FormatException] for anything with more than two
  /// fractional digits or non-numeric content.
  factory Money.parse(String input) {
    final s = input.trim();
    final match = RegExp(r'^(-)?(\d+)(?:\.(\d{1,2}))?$').firstMatch(s);
    if (match == null) {
      throw FormatException('Invalid money amount', input);
    }
    final negative = match.group(1) != null;
    final whole = int.parse(match.group(2)!);
    final frac = (match.group(3) ?? '').padRight(2, '0');
    final value = whole * 100 + (frac.isEmpty ? 0 : int.parse(frac));
    return Money.paise(negative ? -value : value);
  }

  final int paise;

  bool get isZero => paise == 0;
  bool get isNegative => paise < 0;
  bool get isPositive => paise > 0;

  Money operator +(Money other) => Money.paise(paise + other.paise);
  Money operator -(Money other) => Money.paise(paise - other.paise);
  Money operator -() => Money.paise(-paise);

  /// Multiplies by an integer quantity (e.g. shares). Exact.
  Money times(int quantity) => Money.paise(paise * quantity);

  /// Divides by an integer, rounding half away from zero to the nearest paisa.
  Money dividedBy(int divisor) => Money.paise(divRound(paise, divisor));

  /// Scales this amount by `numerator / denominator` using arbitrary precision
  /// for the intermediate product, so very large values cannot overflow.
  Money scaled(int numerator, int denominator) {
    final product = BigInt.from(paise) * BigInt.from(numerator);
    return Money.paise(_bigDivRound(product, BigInt.from(denominator)));
  }

  Money abs() => isNegative ? -this : this;

  /// Percentage change of this amount relative to [base], expressed in
  /// basis points (1 bp = 0.01%). Returns 0 when [base] is zero.
  BasisPoints percentOf(Money base) {
    if (base.isZero) return const BasisPoints(0);
    final scaled = BigInt.from(paise) * BigInt.from(10000);
    return BasisPoints(_bigDivRound(scaled, BigInt.from(base.paise)));
  }

  bool operator <(Money other) => paise < other.paise;
  bool operator <=(Money other) => paise <= other.paise;
  bool operator >(Money other) => paise > other.paise;
  bool operator >=(Money other) => paise >= other.paise;

  static Money max(Money a, Money b) => a >= b ? a : b;
  static Money min(Money a, Money b) => a <= b ? a : b;

  @override
  int compareTo(Money other) => paise.compareTo(other.paise);

  @override
  bool operator ==(Object other) => other is Money && other.paise == paise;

  @override
  int get hashCode => paise.hashCode;

  /// Plain decimal representation, e.g. `-1234.50`. Use the formatters in
  /// `core/formatting` for user-facing output.
  @override
  String toString() {
    final sign = paise < 0 ? '-' : '';
    final abs = paise.abs();
    final rupees = abs ~/ 100;
    final p = (abs % 100).toString().padLeft(2, '0');
    return '$sign$rupees.$p';
  }

  int toJson() => paise;
  static Money fromJson(Object? json) => Money.paise((json as num).toInt());
}

/// A percentage expressed in basis points (1 bp = 0.01%), kept as an integer
/// so that percentage maths is exact and displayable with two decimals.
@immutable
class BasisPoints implements Comparable<BasisPoints> {
  const BasisPoints(this.value);
  final int value;

  bool get isNegative => value < 0;
  bool get isPositive => value > 0;

  @override
  int compareTo(BasisPoints other) => value.compareTo(other.value);

  @override
  bool operator ==(Object other) => other is BasisPoints && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() {
    final sign = value < 0 ? '-' : '';
    final abs = value.abs();
    return '$sign${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
  }
}

/// Integer division rounding half away from zero.
int divRound(int numerator, int denominator) {
  if (denominator == 0) throw ArgumentError('Division by zero');
  return _bigDivRound(BigInt.from(numerator), BigInt.from(denominator));
}

int _bigDivRound(BigInt numerator, BigInt denominator) {
  if (denominator == BigInt.zero) throw ArgumentError('Division by zero');
  final negative = (numerator.isNegative) != (denominator.isNegative);
  final n = numerator.abs();
  final d = denominator.abs();
  var q = n ~/ d;
  final r = n.remainder(d);
  if (r * BigInt.two >= d) q += BigInt.one;
  return (negative ? -q : q).toInt();
}

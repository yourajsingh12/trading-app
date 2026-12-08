import 'package:flutter/foundation.dart';

import '../../../core/money/money.dart';

enum TickDirection { up, down, unchanged }

/// Immutable snapshot of a stock's market state at one point in time.
@immutable
class Quote {
  const Quote({
    required this.symbol,
    required this.ltp,
    required this.previousClose,
    required this.open,
    required this.high,
    required this.low,
    required this.direction,
    required this.sequence,
    required this.timestamp,
  });

  final String symbol;

  /// Last traded price.
  final Money ltp;
  final Money previousClose;
  final Money open;
  final Money high;
  final Money low;

  /// Direction of the most recent move (drives the green/red flash).
  final TickDirection direction;

  /// Monotonic per-symbol sequence number; lets consumers detect staleness
  /// and guarantees ordering.
  final int sequence;
  final DateTime timestamp;

  Money get change => ltp - previousClose;
  BasisPoints get changePercent => change.percentOf(previousClose);

  @override
  String toString() => 'Quote($symbol $ltp #$sequence)';
}

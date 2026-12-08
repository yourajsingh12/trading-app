import 'package:flutter/foundation.dart';

import '../../../core/money/money.dart';

/// Static reference data for a tradable instrument.
@immutable
class Stock {
  const Stock({
    required this.symbol,
    required this.name,
    required this.previousClose,
    required this.annualVolatilityBps,
  });

  final String symbol;
  final String name;

  /// Yesterday's closing price; day change is measured against this.
  final Money previousClose;

  /// Used by the mock feed to give each stock a different "personality".
  final int annualVolatilityBps;

  @override
  bool operator ==(Object other) => other is Stock && other.symbol == symbol;

  @override
  int get hashCode => symbol.hashCode;
}

/// The fixed universe of 10 NSE stocks used throughout the app.
abstract final class Instruments {
  static final List<Stock> all = List.unmodifiable([
    Stock(symbol: 'RELIANCE', name: 'Reliance Industries', previousClose: Money.parse('2948.60'), annualVolatilityBps: 2400),
    Stock(symbol: 'TCS', name: 'Tata Consultancy Services', previousClose: Money.parse('4128.35'), annualVolatilityBps: 2000),
    Stock(symbol: 'INFY', name: 'Infosys', previousClose: Money.parse('1876.90'), annualVolatilityBps: 2600),
    Stock(symbol: 'HDFCBANK', name: 'HDFC Bank', previousClose: Money.parse('1712.45'), annualVolatilityBps: 2100),
    Stock(symbol: 'ICICIBANK', name: 'ICICI Bank', previousClose: Money.parse('1289.15'), annualVolatilityBps: 2300),
    Stock(symbol: 'SBIN', name: 'State Bank of India', previousClose: Money.parse('812.70'), annualVolatilityBps: 2900),
    Stock(symbol: 'ITC', name: 'ITC', previousClose: Money.parse('468.25'), annualVolatilityBps: 1800),
    Stock(symbol: 'LT', name: 'Larsen & Toubro', previousClose: Money.parse('3654.80'), annualVolatilityBps: 2500),
    Stock(symbol: 'BHARTIARTL', name: 'Bharti Airtel', previousClose: Money.parse('1598.05'), annualVolatilityBps: 2200),
    Stock(symbol: 'AXISBANK', name: 'Axis Bank', previousClose: Money.parse('1143.50'), annualVolatilityBps: 2700),
  ]);

  static final Map<String, Stock> _bySymbol = {for (final s in all) s.symbol: s};

  static List<String> get symbols => [for (final s in all) s.symbol];

  static bool isKnown(String symbol) => _bySymbol.containsKey(symbol);

  /// Throws [ArgumentError] for unknown symbols.
  static Stock bySymbol(String symbol) =>
      _bySymbol[symbol] ?? (throw ArgumentError.value(symbol, 'symbol', 'Unknown instrument'));
}

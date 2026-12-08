import 'dart:async';

import 'package:trading_app/core/money/money.dart';
import 'package:trading_app/features/market/data/market_data_feed.dart';
import 'package:trading_app/features/market/domain/quote.dart';
import 'package:trading_app/features/market/domain/stock.dart';

/// Deterministic feed for tests: prices only change when [setPrice] is called.
class FakeFeed implements MarketDataFeed {
  FakeFeed({Map<String, String>? prices}) {
    for (final s in Instruments.all) {
      final p = prices?[s.symbol] != null ? Money.parse(prices![s.symbol]!) : s.previousClose;
      _latest[s.symbol] = _quote(s.symbol, p, s.previousClose, 0, TickDirection.unchanged);
    }
  }

  final _latest = <String, Quote>{};
  final _controllers = <String, StreamController<Quote>>{};
  final _status = StreamController<FeedStatus>.broadcast();
  FeedStatus _s = FeedStatus.live;
  double _rate = 1;

  /// Number of active listeners for a symbol (to assert unsubscription).
  int listenerCount(String symbol) => _listeners[symbol] ?? 0;
  final _listeners = <String, int>{};

  void setPrice(String symbol, String price) {
    final prev = _latest[symbol]!;
    final p = Money.parse(price);
    final q = _quote(
      symbol,
      p,
      prev.previousClose,
      prev.sequence + 1,
      p > prev.ltp ? TickDirection.up : (p < prev.ltp ? TickDirection.down : TickDirection.unchanged),
    );
    _latest[symbol] = q;
    _controllers[symbol]?.add(q);
  }

  static Quote _quote(String s, Money p, Money prev, int seq, TickDirection d) => Quote(
        symbol: s,
        ltp: p,
        previousClose: prev,
        open: p,
        high: p,
        low: p,
        direction: d,
        sequence: seq,
        timestamp: DateTime(2026),
      );

  @override
  Quote latest(String symbol) => _latest[symbol]!;

  @override
  Stream<Quote> watch(String symbol) {
    final c = _controllers.putIfAbsent(symbol, () {
      late final StreamController<Quote> ctl;
      ctl = StreamController<Quote>.broadcast(
        sync: true,
        onListen: () => _listeners[symbol] = (_listeners[symbol] ?? 0) + 1,
        onCancel: () => _listeners[symbol] = 0,
      );
      return ctl;
    });
    return c.stream;
  }

  @override
  Stream<FeedStats> get stats => const Stream.empty();

  @override
  Stream<FeedStatus> get statusChanges => _status.stream;

  @override
  FeedStatus get status => _s;

  @override
  double get ticksPerSecondPerStock => _rate;

  @override
  set ticksPerSecondPerStock(double v) => _rate = v;

  @override
  void start() {
    _s = FeedStatus.live;
    _status.add(_s);
  }

  @override
  void pause() {
    _s = FeedStatus.paused;
    _status.add(_s);
  }

  @override
  void dispose() {}
}

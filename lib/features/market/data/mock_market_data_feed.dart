import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../core/config/app_config.dart';
import '../../../core/money/money.dart';
import '../domain/quote.dart';
import '../domain/stock.dart';
import 'market_data_feed.dart';

/// A self-contained simulated exchange feed.
///
/// ### Model
/// * Each stock follows a random walk with mild mean reversion towards a
///   per-day "fair value", producing believable intraday wiggles.
/// * Prices are integers in paise and always snap to the ₹0.05 tick size.
/// * Prices are clamped inside a ±10% circuit band around previous close.
/// * Per-tick volatility is scaled by `1/sqrt(rate)` so raising the tick rate
///   produces *more frequent* updates, not wilder prices.
/// * Tick arrival is jittered per stock so stocks don't all move in lockstep.
///
/// ### Throughput / conflation
/// Ticks are *generated* at the configured rate but *published* in batches
/// every [publishInterval] (~30 Hz). Within one batch only the latest price of
/// each stock is emitted (conflation), and stocks whose price did not change
/// are not emitted at all. This bounds the UI work to at most
/// `stocks × 30` cheap row updates per second no matter how high the raw tick
/// rate is — the same technique real trading terminals use.
class MockMarketDataFeed implements MarketDataFeed {
  MockMarketDataFeed({
    List<Stock>? instruments,
    double ticksPerSecondPerStock = AppConfig.defaultTicksPerSecondPerStock,
    this.publishInterval = AppConfig.feedPublishInterval,
    math.Random? random,
    DateTime Function()? clock,
  })  : _random = random ?? math.Random(),
        _clock = clock ?? DateTime.now,
        _rate = _validateRate(ticksPerSecondPerStock) {
    for (final stock in instruments ?? Instruments.all) {
      _states[stock.symbol] = _SymbolState.open(stock, _random, _clock());
    }
  }

  final Duration publishInterval;
  final math.Random _random;
  final DateTime Function() _clock;

  final Map<String, _SymbolState> _states = {};
  final Map<String, StreamController<Quote>> _controllers = {};
  final StreamController<FeedStats> _statsController = StreamController.broadcast();
  final StreamController<FeedStatus> _statusController = StreamController.broadcast();

  double _rate;
  FeedStatus _status = FeedStatus.paused;
  Timer? _timer;
  final Stopwatch _batchClock = Stopwatch();
  bool _disposed = false;

  // Stats accounting (reset every second).
  final Stopwatch _statsClock = Stopwatch();
  int _ticksThisWindow = 0;
  int _publishesThisWindow = 0;

  static double _validateRate(double rate) {
    if (rate.isNaN || rate <= 0) {
      throw ArgumentError.value(rate, 'ticksPerSecondPerStock', 'must be > 0');
    }
    return rate;
  }

  // ---------------------------------------------------------------------------
  // MarketDataFeed
  // ---------------------------------------------------------------------------

  @override
  Quote latest(String symbol) => _stateFor(symbol).quote;

  @override
  Stream<Quote> watch(String symbol) {
    _stateFor(symbol); // validates symbol
    return _controllers
        .putIfAbsent(symbol, () => StreamController<Quote>.broadcast(sync: true))
        .stream;
  }

  @override
  Stream<FeedStats> get stats => _statsController.stream;

  @override
  Stream<FeedStatus> get statusChanges => _statusController.stream;

  @override
  FeedStatus get status => _status;

  @override
  double get ticksPerSecondPerStock => _rate;

  @override
  set ticksPerSecondPerStock(double value) => _rate = _validateRate(value);

  @override
  void start() {
    _assertNotDisposed();
    if (_status == FeedStatus.live) return;
    _batchClock
      ..reset()
      ..start();
    _statsClock
      ..reset()
      ..start();
    _timer = Timer.periodic(publishInterval, (_) => _onTimer());
    _setStatus(FeedStatus.live);
  }

  @override
  void pause() {
    if (_status == FeedStatus.paused) return;
    _timer?.cancel();
    _timer = null;
    _batchClock.stop();
    _statsClock.stop();
    _setStatus(FeedStatus.paused);
    if (!_statsController.isClosed) _statsController.add(FeedStats.zero);
  }

  @override
  void dispose() {
    if (_disposed) return;
    _timer?.cancel();
    _disposed = true;
    for (final c in _controllers.values) {
      c.close();
    }
    _statsController.close();
    _statusController.close();
  }

  // ---------------------------------------------------------------------------
  // Simulation
  // ---------------------------------------------------------------------------

  void _onTimer() {
    final elapsedUs = _batchClock.elapsedMicroseconds;
    _batchClock
      ..reset()
      ..start();
    // Cap catch-up after the app was suspended so we don't emit a burst.
    final seconds = math.min(elapsedUs / 1e6, 1.0);
    advance(seconds);

    if (_statsClock.elapsedMilliseconds >= 1000) {
      final scale = 1000 / _statsClock.elapsedMilliseconds;
      _statsController.add(FeedStats(
        ticksPerSecond: (_ticksThisWindow * scale).round(),
        publishesPerSecond: (_publishesThisWindow * scale).round(),
      ));
      _ticksThisWindow = 0;
      _publishesThisWindow = 0;
      _statsClock
        ..reset()
        ..start();
    }
  }

  /// Simulates [seconds] of market activity and publishes one conflated
  /// update per stock whose price changed. Exposed for deterministic tests.
  @visibleForTesting
  void advance(double seconds) {
    if (_disposed) return;
    final now = _clock();
    // Per-tick sigma scaled so volatility per unit time is rate-independent.
    final rateScale = 1 / math.sqrt(_rate);

    for (final state in _states.values) {
      // Jittered arrival: expected `rate * dt` ticks, spread randomly.
      state.pendingTicks += _rate * seconds * (0.5 + _random.nextDouble());
      final n = state.pendingTicks.floor();
      if (n == 0) continue;
      state.pendingTicks -= n;
      _ticksThisWindow += n;

      final before = state.quote.ltp;
      var price = before.paise;
      for (var i = 0; i < n; i++) {
        price = state.step(price, _gaussian(), rateScale);
      }
      if (price == before.paise) continue; // nothing visible changed

      state.publish(Money.paise(price), now);
      _publishesThisWindow++;
      final controller = _controllers[state.stock.symbol];
      if (controller != null && controller.hasListener) {
        controller.add(state.quote);
      }
    }
  }

  double _gaussian() {
    // Box–Muller transform.
    final u1 = 1.0 - _random.nextDouble();
    final u2 = _random.nextDouble();
    return math.sqrt(-2.0 * math.log(u1)) * math.cos(2 * math.pi * u2);
  }

  _SymbolState _stateFor(String symbol) =>
      _states[symbol] ?? (throw ArgumentError.value(symbol, 'symbol', 'Unknown instrument'));

  void _setStatus(FeedStatus s) {
    _status = s;
    if (!_statusController.isClosed) _statusController.add(s);
  }

  void _assertNotDisposed() {
    if (_disposed) throw StateError('MockMarketDataFeed has been disposed');
  }
}

class _SymbolState {
  _SymbolState._(this.stock, this.quote, this.fairValuePaise, this.lowerBand,
      this.upperBand, this.pendingTicks);

  factory _SymbolState.open(Stock stock, math.Random random, DateTime now) {
    final prev = stock.previousClose.paise;
    final tick = AppConfig.tickSizePaise;
    int snap(double p) => (p / tick).round() * tick;

    // Opening gap of up to ±1%, and a fair value of up to ±2% for the day.
    final open = snap(prev * (1 + (random.nextDouble() - 0.5) * 0.02));
    final fair = prev * (1 + (random.nextDouble() - 0.5) * 0.04);
    final band = prev * AppConfig.circuitLimitBps / 10000;

    final openMoney = Money.paise(open);
    return _SymbolState._(
      stock,
      Quote(
        symbol: stock.symbol,
        ltp: openMoney,
        previousClose: stock.previousClose,
        open: openMoney,
        high: openMoney,
        low: openMoney,
        direction: TickDirection.unchanged,
        sequence: 0,
        timestamp: now,
      ),
      fair,
      snap(prev - band),
      snap(prev + band),
      random.nextDouble(), // random phase so stocks don't tick together
    );
  }

  final Stock stock;
  Quote quote;
  final double fairValuePaise;
  final int lowerBand;
  final int upperBand;
  double pendingTicks;

  /// One random-walk step. Returns the new price in paise (tick-aligned).
  int step(int pricePaise, double z, double rateScale) {
    const tick = AppConfig.tickSizePaise;
    // ~0.15 × annual vol (in %) basis points per tick at 1 tick/s — a visibly
    // lively but plausible intraday move.
    final sigma = pricePaise * (stock.annualVolatilityBps * 0.0015 / 10000) * rateScale;
    final reversion = (fairValuePaise - pricePaise) * 0.004 * rateScale;
    final next = ((pricePaise + reversion + sigma * z) / tick).round() * tick;
    return next.clamp(math.max(lowerBand, tick), upperBand);
  }

  void publish(Money ltp, DateTime now) {
    final prev = quote;
    quote = Quote(
      symbol: prev.symbol,
      ltp: ltp,
      previousClose: prev.previousClose,
      open: prev.open,
      high: Money.max(prev.high, ltp),
      low: Money.min(prev.low, ltp),
      direction: ltp > prev.ltp
          ? TickDirection.up
          : (ltp < prev.ltp ? TickDirection.down : TickDirection.unchanged),
      sequence: prev.sequence + 1,
      timestamp: now,
    );
  }
}

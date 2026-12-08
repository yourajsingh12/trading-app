import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/config/app_config.dart';
import 'package:trading_app/features/market/data/mock_market_data_feed.dart';
import 'package:trading_app/features/market/domain/quote.dart';
import 'package:trading_app/features/market/domain/stock.dart';

void main() {
  MockMarketDataFeed feed({double rate = 1}) =>
      MockMarketDataFeed(random: Random(42), ticksPerSecondPerStock: rate);

  test('seeds a quote for every instrument', () {
    final f = feed();
    for (final s in Instruments.symbols) {
      expect(f.latest(s).symbol, s);
      expect(f.latest(s).sequence, 0);
    }
    expect(() => f.latest('NOPE'), throwsArgumentError);
    expect(() => f.watch('NOPE'), throwsArgumentError);
  });

  test('prices stay on the ₹0.05 tick grid and inside the circuit band', () {
    final f = feed(rate: 20);
    for (var i = 0; i < 2000; i++) {
      f.advance(0.033);
    }
    for (final s in Instruments.all) {
      final q = f.latest(s.symbol);
      expect(q.ltp.paise % AppConfig.tickSizePaise, 0);
      final band = s.previousClose.paise * AppConfig.circuitLimitBps ~/ 10000;
      expect(q.ltp.paise, inInclusiveRange(s.previousClose.paise - band - 5, s.previousClose.paise + band + 5));
      expect(q.low <= q.ltp && q.ltp <= q.high, isTrue);
      expect(q.sequence, greaterThan(0));
    }
  });

  test('conflates: at most one update per stock per batch, only to its own subscribers', () {
    final f = feed(rate: 200); // ~6–7 raw ticks per stock per 33ms batch
    final tcs = <Quote>[];
    final infy = <Quote>[];
    f.watch('TCS').listen(tcs.add);
    f.watch('INFY').listen(infy.add);

    const batches = 100;
    for (var i = 0; i < batches; i++) {
      f.advance(0.033);
    }
    expect(tcs.length, lessThanOrEqualTo(batches));
    expect(tcs.length, greaterThan(batches ~/ 2));
    expect(tcs.every((q) => q.symbol == 'TCS'), isTrue);
    expect(infy.every((q) => q.symbol == 'INFY'), isTrue);
    // Sequence numbers are strictly increasing; direction matches the move.
    for (var i = 1; i < tcs.length; i++) {
      expect(tcs[i].sequence, greaterThan(tcs[i - 1].sequence));
      final dir = tcs[i].ltp > tcs[i - 1].ltp ? TickDirection.up : TickDirection.down;
      expect(tcs[i].direction, dir);
    }
    expect(f.latest('TCS'), same(tcs.last));
  });

  test('rejects invalid tick rates', () {
    final f = feed();
    expect(() => f.ticksPerSecondPerStock = 0, throwsArgumentError);
    expect(() => f.ticksPerSecondPerStock = -1, throwsArgumentError);
    f.ticksPerSecondPerStock = 5;
    expect(f.ticksPerSecondPerStock, 5);
  });
}

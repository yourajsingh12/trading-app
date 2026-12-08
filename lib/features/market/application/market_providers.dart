import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../data/market_data_feed.dart';
import '../data/mock_market_data_feed.dart';
import '../domain/quote.dart';

/// The one feed instance for the whole app (single source of price truth).
final marketDataFeedProvider = Provider<MarketDataFeed>((ref) {
  final feed = MockMarketDataFeed()..start();
  ref.onDispose(feed.dispose);
  return feed;
});

/// Live quote for a single symbol.
///
/// * `family` — one independent provider per symbol, so a tick for TCS only
///   notifies widgets that display TCS.
/// * `autoDispose` — when the last widget showing a symbol goes away (e.g. a
///   stock is removed from a watchlist) the subscription to the feed is
///   cancelled and that row stops receiving updates.
/// * The initial value is always read from the feed's latest snapshot, so
///   returning to a screen never shows stale prices.
final quoteProvider =
    NotifierProvider.autoDispose.family<QuoteNotifier, Quote, String>(QuoteNotifier.new);

class QuoteNotifier extends AutoDisposeFamilyNotifier<Quote, String> {
  @override
  Quote build(String symbol) {
    final feed = ref.watch(marketDataFeedProvider);
    final sub = feed.watch(symbol).listen((q) => state = q);
    ref.onDispose(sub.cancel);
    return feed.latest(symbol);
  }
}

/// User-adjustable feed settings (tick rate + live/paused).
class FeedSettings {
  const FeedSettings({required this.ticksPerSecondPerStock, required this.status});
  final double ticksPerSecondPerStock;
  final FeedStatus status;

  bool get isLive => status == FeedStatus.live;

  FeedSettings copyWith({double? ticksPerSecondPerStock, FeedStatus? status}) => FeedSettings(
        ticksPerSecondPerStock: ticksPerSecondPerStock ?? this.ticksPerSecondPerStock,
        status: status ?? this.status,
      );
}

final feedSettingsProvider =
    NotifierProvider<FeedSettingsController, FeedSettings>(FeedSettingsController.new);

class FeedSettingsController extends Notifier<FeedSettings> {
  MarketDataFeed get _feed => ref.read(marketDataFeedProvider);

  @override
  FeedSettings build() {
    final feed = ref.watch(marketDataFeedProvider);
    final sub = feed.statusChanges.listen((s) => state = state.copyWith(status: s));
    ref.onDispose(sub.cancel);
    return FeedSettings(ticksPerSecondPerStock: feed.ticksPerSecondPerStock, status: feed.status);
  }

  void setTickRate(double ticksPerSecondPerStock) {
    final clamped = ticksPerSecondPerStock.clamp(
      AppConfig.minTicksPerSecondPerStock,
      AppConfig.maxTicksPerSecondPerStock,
    );
    _feed.ticksPerSecondPerStock = clamped;
    state = state.copyWith(ticksPerSecondPerStock: clamped);
  }

  void toggleLive() => state.isLive ? _feed.pause() : _feed.start();
}

final feedStatsProvider = StreamProvider<FeedStats>((ref) {
  return ref.watch(marketDataFeedProvider).stats;
});

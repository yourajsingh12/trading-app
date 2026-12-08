import '../money/money.dart';

/// Central tunables. Anything a reviewer might want to tweak lives here.
abstract final class AppConfig {
  /// Default tick rate of the mock feed, per stock. The live value can be
  /// changed at runtime from Profile → Market feed.
  static const double defaultTicksPerSecondPerStock = 1.0;

  /// Range offered by the tick-rate slider. 10/s × 10 stocks = 100 ticks/s.
  static const double minTicksPerSecondPerStock = 0.2;
  static const double maxTicksPerSecondPerStock = 20.0;
  static const double stressTicksPerSecondPerStock = 10.0;

  /// The feed generates ticks continuously but publishes them to the UI in
  /// conflated batches at this cadence (~30 fps). Raising the tick rate
  /// therefore never increases the UI rebuild rate beyond this.
  static const Duration feedPublishInterval = Duration(milliseconds: 33);

  /// Exchange tick size: ₹0.05.
  static const int tickSizePaise = 5;

  /// Daily price band (circuit limit) around previous close, in basis points.
  static const int circuitLimitBps = 1000; // ±10%

  /// Starting wallet balance for a fresh install.
  static const Money initialWalletBalance = Money.rupees(1000000); // ₹10 L

  /// Max shares per order (exchange "freeze quantity" style guard).
  static const int maxOrderQuantity = 100000;

  static const int maxWatchlists = 10;
  static const int maxWatchlistNameLength = 24;
}

# 021 Trade — Flutter trading app

A simulated NSE trading app with **watchlists**, a **live market overview**, a **Buy/Sell ticket** and **holdings with live P&L**. It runs on a self-contained mock market-data feed. There is no backend.

## Run

```bash
flutter pub get && flutter run
```

You need Flutter **stable** (built and tested on 3.35.7 / Dart 3.9). There is no extra setup. It runs on Android, iOS, web, Windows, macOS and Linux.

```bash
flutter test      # 36 unit, provider and widget tests
flutter analyze   # no issues
```

> Windows desktop builds that use plugins need Developer Mode turned on (`start ms-settings:developers`). Android, iOS and web don't.

## Features

| # | Feature | Where |
|---|---------|-------|
| 1 | **Watchlist**: several lists (create, rename, delete), a stock picker with search, drag to reorder, swipe to remove with undo, live rows, an empty state, persisted | `Watchlist` tab |
| 2 | **Live prices**: all 10 stocks with LTP, change, change %, a green/red flash, a day-range bar, market breadth and a feed-health strip | `Market` tab |
| 3 | **Buy/Sell ticket**: pre-filled from any row, live LTP and order value, inline validation, a "Max" shortcut, a confirmation screen, persisted wallet and orders | Tap any row |
| 4 | **Holdings**: qty, avg cost, LTP, current value, P&L ₹/%; live sorting by P&L, symbol or value; aggregate summary; empty state; persisted | `Portfolio` tab |
| + | Order history, feed controls (tick rate, pause, stress presets, measured throughput), performance overlay, light/dark theme, reset data | `Orders` and `Profile` tabs |

**Tick rate** is set by `AppConfig.defaultTicksPerSecondPerStock` (default 1/s per stock). You can change it at runtime under **Profile → Market data feed**, using the slider or the presets from *Calm 0.5* to *Max 20* (20 × 10 stocks = 200 ticks/s). Turn on **Performance overlay** to check frame times under stress.

## Architecture

Folders are feature-first, with domain / data / application / presentation layers inside each feature. Riverpod handles state and DI, and go_router handles navigation.

```
lib/
  main.dart                     bootstrap: warm SharedPreferences, ProviderScope
  app/                          MaterialApp, router (StatefulShellRoute), shell, theme
  core/
    money/money.dart            Money (int paise) + BasisPoints, exact arithmetic
    formatting/formatters.dart  ₹ Indian grouping (1,23,456.78), %, qty: no doubles
    persistence/                KeyValueStore interface, SharedPreferences impl, JsonDocument
    config/app_config.dart      all tunables (tick rate, wallet, limits)
  features/
    market/      domain (Stock, Quote) · data (MarketDataFeed, MockMarketDataFeed)
                 application (quoteProvider, feed settings/stats) · presentation
    watchlist/   domain · data (repository) · application (controller) · presentation
    portfolio/   domain (Portfolio, Holding, Order, OrderRules) · data · application
                 (PortfolioController, holdings sort/summary providers) · presentation
    orders/      ticket, confirmation, history screens
    settings/    profile, feed and appearance settings
  shared/widgets PriceFlash, EmptyState, ChangeText, …
test/            mirrors lib/, plus a deterministic FakeFeed
```

### The feed is the single source of price data
`MarketDataFeed` is an interface. In production it could be a websocket client. `MockMarketDataFeed` is the one implementation, provided once through `marketDataFeedProvider`. Every price on every screen (watchlist, market, ticket, holdings, summary) comes from `quoteProvider(symbol)`. That is why two watchlists that hold the same stock always show the same price.

How the mock feed behaves:
- Each price follows a random walk with mild mean reversion. Prices are **integer paise snapped to the ₹0.05 tick**, and they're **clamped to a ±10% circuit band**.
- Per-tick volatility scales with `1/√rate`, so a higher tick rate gives *more frequent* updates, not wilder prices.
- Ticks arrive with random jitter for each stock, so stocks don't move in lockstep.

### Realtime under load
1. **Conflation at the source.** The feed *generates* ticks at any rate but *publishes* in ~30 Hz batches. Each batch sends at most one update per stock (the latest), and only when the price actually changed. UI work therefore has a fixed ceiling, however high the tick rate goes.
2. **Per-symbol subscriptions.** `quoteProvider` is a `family`, so a TCS tick only notifies widgets that show TCS.
3. **Small rebuild scopes.** Within a row, only the live-price `Consumer` rebuilds. The symbol and name parts are built once. Each flash sits in a `RepaintBoundary`, and prices use **tabular figures** so digits don't shift sideways as they tick.
4. **`autoDispose`.** When a stock is removed from a watchlist, its row unmounts and the feed subscription is cancelled. A unit test checks this.
5. **No stale prices.** A quote provider always starts from `feed.latest(symbol)`, so leaving a screen and coming back shows current prices immediately.
6. **Correct binding after reorder.** Rows are keyed by `watchlistId/symbol`, never by index, so each element keeps its own subscription when rows move.
7. **Live holdings sort without full rebuilds.** `holdingsOrderProvider` recomputes on ticks but returns a `SymbolOrder` with **value equality**. The list rebuilds only when the order actually changes, for example when a row crosses from loss to gain. Each row still updates on its own.

### Money and decimals
- `Money` is an **integer number of paise**. Doubles never touch money: parsing goes from string to int, and formatting goes from int to string.
- Percentages are integer **basis points**, shown with two decimals.
- Division is the only lossy step. It is explicit (`dividedBy`, `scaled`, `percentOf`), rounds half away from zero, and uses `BigInt` intermediates so values can't overflow.
- Holdings store the exact **total invested** amount, not an average price. Average cost is derived and rounded only for display, so repeated buys never build up rounding drift in P&L.
- A partial sell scales cost basis pro rata, which keeps the average cost unchanged.
- The summary is built from the same exact integers as the rows, so **total = Σ rows** at all times. A test checks this.

### Orders, validation and persistence
- `OrderRules` is pure. It parses quantity input and rejects empty, zero, negative, fractional (`1.5`, `2.0`), non-numeric and above-limit (>100,000) values, each with its own message. It validates funds for buys and held quantity for sells, then executes the order.
- The ticket runs these rules **on every rebuild** (each keystroke and each tick). That way the projected value and any "insufficient funds" error follow the live price, and the submit button stays disabled while the order is invalid.
- At submit, `PortfolioController` reads the LTP **once** (the execution price), validates again, and computes the new portfolio. It **persists first and publishes state second**: if the write fails, nothing changes and the user sees an error. It also guards against double submits and refuses orders while the feed is paused.
- Wallet, holdings and orders live in **one JSON document under one key**, so a trade is saved atomically.
- Watchlists live in their own document. If persisted data is corrupt, the app logs it and falls back to defaults instead of crashing.

## Testing

| Suite | What it proves |
|-------|----------------|
| `core/money_test` | no float drift (1000 × 0.10 = 100.00), rounding, overflow safety, Indian formatting |
| `market/mock_market_data_feed_test` | tick-grid alignment, circuit band, conflation (≤1 update/stock/batch), per-symbol isolation, monotonic sequence and direction |
| `portfolio/order_rules_test` | quantity parsing edge cases, funds and holdings checks, exact average cost, sell-to-zero removes the holding, JSON round trip |
| `portfolio/portfolio_and_holdings_test` | execution at the LTP at submit time, persistence across a "restart", failed write leaves state untouched, paused feed blocks orders, live re-sort on a P&L crossover, no notification when the order is unchanged, summary = Σ rows, autoDispose unsubscribes |
| `watchlist/watchlist_controller_test` | CRUD and name validation, reorder semantics, persistence across restart, corrupt-data fallback |
| `widget/app_flow_test` | a row updates in place and opens a pre-filled ticket; inline errors block submit; projected value follows ticks; a buy succeeds; every tab renders without overflow; empty state |

## Design notes and trade-offs
- **SharedPreferences** stores a few small JSON documents. Reads come from a cache that's warmed before the first frame, so restored state appears with no loading flicker. A real broker app would use SQLite (drift) for order history at scale. The `KeyValueStore` and repository seams keep that swap local.
- **Market orders only.** Orders fill instantly at the LTP. There's no order book, partial fills or brokerage charges.
- **Riverpod 2.6** was chosen for its stable, widely known API.

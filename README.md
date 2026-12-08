# Trading App (Flutter)

A Flutter app for simulated stock trading with **Watchlists**, **Live Prices**, a **Buy/Sell Ticket** and **Holdings**. A mock market-data feed built into the app powers every price. There is no backend.

> **Repository:** https://github.com/yourajsingh12/trading-app

## 🎥 Walkthrough video

A demo of every feature end to end: Watchlist, Live Prices, Buy/Sell Ticket and Holdings.

▶️ **[Watch the walkthrough video](https://github.com/yourajsingh12/trading-app/raw/main/docs/walkthrough.mp4)** (MP4, ~38 MB · plays in the browser or downloads)

File in repo: [`docs/walkthrough.mp4`](docs/walkthrough.mp4)

---

## Contents
- [Walkthrough video](#-walkthrough-video)
- [How to run](#how-to-run)
- [Stack](#stack)
- [Stocks](#stocks)
- [Feature 1: Watchlist](#feature-1-watchlist)
- [Feature 2: Live Prices](#feature-2-live-prices)
- [Feature 3: Buy/Sell Ticket](#feature-3-buysell-ticket)
- [Feature 4: Holdings](#feature-4-holdings)
- [What we look for: how it is addressed](#what-we-look-for-how-it-is-addressed)
- [Architecture and folder structure](#architecture-and-folder-structure)
- [Mock market-data feed design](#mock-market-data-feed-design)
- [Tests](#tests)
- [LLM usage](#llm-usage)
- [Assumptions and trade-offs](#assumptions-and-trade-offs)

---

## How to run

```bash
git clone https://github.com/yourajsingh12/trading-app.git
cd trading-app
flutter pub get && flutter run
```

That's all. There are no API keys, no backend, no code generation and no extra setup.

```bash
flutter test      # 36 unit + provider + widget tests
flutter analyze   # No issues found
```

- Built and tested on **Flutter 3.35.7 (stable)** / Dart 3.9.
- Runs on Android, iOS and Web (`flutter run -d chrome`), plus desktop.
- *Windows desktop only:* Flutter plugins need Developer Mode (`start ms-settings:developers`). Android, iOS and Web don't.

## Stack

| Concern | Choice | Why |
|---|---|---|
| Framework | Flutter (stable) | as required |
| State management / DI | `flutter_riverpod` 2.6 | per-symbol `family` providers, `autoDispose`, `select` for fine-grained rebuilds |
| Navigation | `go_router` | bottom-tab shell (`StatefulShellRoute`) + full-screen ticket/confirmation routes |
| Persistence | `shared_preferences` | zero setup; wrapped behind a `KeyValueStore` interface |
| Market data | **custom mock feed** (`MockMarketDataFeed`) | no real backend, as required |

## Stocks

The app uses exactly these 10 stocks everywhere. Starting prices (previous close) are defined in `lib/features/market/domain/stock.dart`:

| Symbol | Name | Start price (₹) |
|---|---|---|
| RELIANCE | Reliance Industries | 2,948.60 |
| TCS | Tata Consultancy Services | 4,128.35 |
| INFY | Infosys | 1,876.90 |
| HDFCBANK | HDFC Bank | 1,712.45 |
| ICICIBANK | ICICI Bank | 1,289.15 |
| SBIN | State Bank of India | 812.70 |
| ITC | ITC | 468.25 |
| LT | Larsen & Toubro | 3,654.80 |
| BHARTIARTL | Bharti Airtel | 1,598.05 |
| AXISBANK | Axis Bank | 1,143.50 |

The wallet starts at **₹10,00,000**. You can reset it under Profile → Reset app data.

---

## Feature 1: Watchlist
`Watchlist` tab · `lib/features/watchlist/`

### Requirements
| Requirement | Status | How |
|---|---|---|
| Multiple watchlists (create, rename, delete) | ✅ | Tabs across the top, a **New** chip, the ⋮ menu, or long-press a tab. Names are validated: not empty, max 24 chars, unique ignoring case |
| Add stocks via a picker of the 10 stocks | ✅ | ⊕ opens a searchable bottom sheet with live prices; tap to add or remove |
| Reorder by drag | ✅ | Drag the ⋮⋮ handle (`ReorderableListView`) |
| Remove stocks | ✅ | Swipe left, with **Undo** |
| Row shows symbol, last price, change, change % | ✅ | `WatchlistRow` + `LivePriceCell` |
| Live prices update in place | ✅ | Only the price cell rebuilds on a tick |
| Persist across restarts | ✅ | `WatchlistRepository` → JSON in SharedPreferences |
| Tap row → Buy/Sell ticket pre-filled | ✅ | `context.push('/ticket/<SYMBOL>')` |

### Expected scenarios
| Scenario | How it's handled | Verified by |
|---|---|---|
| Restart restores watchlists and their stocks | State is loaded synchronously before the first frame | `watchlist_controller_test`: "persists across restart" |
| Reordered stock keeps the correct live price | Rows are keyed by `watchlistId/symbol`, **never by index**, so each row's subscription moves with it | widget + controller tests |
| Removed stock stops receiving updates and is gone after restart | `quoteProvider` is `autoDispose`, so the feed subscription is cancelled when the row unmounts; the removal is persisted | `portfolio_and_holdings_test`: "autoDispose unsubscribes"; restart test |
| Same stock in two watchlists shows identical prices | Both read the same `quoteProvider(symbol)` from the single feed | by design (one source) |
| Empty watchlist shows an empty state | `EmptyState` with an **Add stocks** button (also shown when no watchlists exist) | `app_flow_test`: "empty watchlist" |
| Tapping a row opens the pre-filled ticket | | `app_flow_test`: "opens a pre-filled ticket" |

---

## Feature 2: Live Prices
`Market` tab · `lib/features/market/`

### Requirements
| Requirement | Status | How |
|---|---|---|
| Live prices for the 10 stocks | ✅ | `MarketScreen` |
| Symbol, LTP, change, change %, flash on update | ✅ | `PriceFlash`: **green** background on an up-tick, **red** on a down-tick, fading over 550 ms |
| Continuous ticks at a realistic rate | ✅ | Jittered arrivals for each stock, on a random walk |
| Configurable tick rate | ✅ | Constant `AppConfig.defaultTicksPerSecondPerStock`, plus a runtime slider and presets in **Profile → Market data feed** (0.2 to 20 ticks/s per stock) |
| Feed is the single source of price data | ✅ | One `marketDataFeedProvider`; every screen reads `quoteProvider(symbol)` |
| Smooth, no jank | ✅ | Conflation, per-symbol rebuilds and `RepaintBoundary` (see below) |

Extras on this screen include a day low/high range bar, an advancers/decliners breadth bar, a LIVE/PAUSED strip with measured ticks/s, and a pause/resume button.

### Expected scenarios
| Scenario | How it's handled |
|---|---|
| Only affected cells change | `quoteProvider` is a **family**: a TCS tick notifies only TCS widgets, and inside the row only the price `Consumer` rebuilds |
| Updates continue smoothly while scrolling | Each flash sits in its own `RepaintBoundary`; digits use tabular figures so they don't shift sideways |
| Stress level (5+ ticks/s per stock = 50+/s overall) | Choose **Stress 10** (100 ticks/s) or **Max 20** (200 ticks/s). The feed **conflates**: it publishes at most one update per stock per ~33 ms batch, so UI work has a fixed ceiling whatever the tick rate. Turn on **Performance overlay** in Profile to watch frame times |
| Up vs down flash differ | Colour comes from `Quote.direction` (up = green, down = red) |
| Navigating away and back shows current prices | A provider's initial value is always `feed.latest(symbol)`, never a cached old value |

---

## Feature 3: Buy/Sell Ticket
Tap any row · `lib/features/orders/` + `lib/features/portfolio/`

### Requirements
| Requirement | Status | How |
|---|---|---|
| Pre-filled stock from a watchlist or holdings row | ✅ | Watchlist/Market rows open with **Buy** selected; Holdings rows open with **Sell** selected |
| Inputs: side (Buy/Sell), quantity | ✅ | Buy/Sell toggle; quantity field with −/+ and a **Max** shortcut |
| Live LTP that updates in real time | ✅ | Header LTP with a flash |
| Order value = qty × LTP at submission | ✅ | The controller reads the LTP **once at submit** and uses it as the execution price |
| Margin check (Buy) and held-qty check (Sell) | ✅ | `OrderRules.validate` |
| Inline validation errors | ✅ | Error text under the field; submit disabled |
| On submit: deduct balance or holdings, record order, go to confirmation | ✅ | `PortfolioController.placeMarketOrder` → `OrderConfirmationScreen` |
| Persist wallet balance and order history | ✅ | Saved atomically with holdings in one JSON document |

### Expected scenarios
| Scenario | How it's handled | Verified by |
|---|---|---|
| LTP changes while the form is open, so price and projected value update | The ticket watches `quoteProvider` and re-runs validation on every tick | `app_flow_test`: "projected value follows ticks" |
| Order value > balance blocks submit with a clear error | e.g. *"Insufficient funds. Required ₹30,00,000.00, available ₹10,00,000.00 (short by ₹20,00,000.00)"* | `order_rules_test`, `app_flow_test` |
| Buy reduces balance by qty × LTP and creates or updates a holding (avg price) | Exact integer maths; average price is derived from the total invested | `order_rules_test`: "buy creates holding, second buy updates qty and average exactly" |
| Selling more than held is blocked | *"You can sell at most N shares"* / *"You don't hold any shares…"* | `order_rules_test`, `portfolio_and_holdings_test` |
| Fractional, negative or zero quantity blocked | Separate messages for `1.5`/`2.0`/`.5`, `-5`, `0`, empty, non-numeric, and above 1,00,000 | `order_rules_test`: parseQuantity |
| Decimal prices give precise maths with no visible drift | `Money` = integer paise (see [Money handling](#money--decimal-handling)) | `money_test`: "1000 × 0.10 = 100.00" |

Extra safeguards:
- If the feed is **paused**, orders are refused (*"Live prices are paused…"*).
- **Double-submit** is guarded.
- If **saving fails**, nothing is charged and an error is shown.

---

## Feature 4: Holdings
`Portfolio` tab · `lib/features/portfolio/`

### Requirements
| Requirement | Status | How |
|---|---|---|
| Symbol, qty, avg cost, LTP, current value, P&L (₹ and %) | ✅ | `HoldingRow` (Kite-style 3-line row) |
| Live LTP and P&L | ✅ | Each row watches only its own quote |
| Sort by P&L, symbol, current value (default P&L ↓) | ✅ | Sort sheet; tap the active option again to flip the direction |
| Summary: total invested, current value, total P&L (₹ and %) | ✅ | `_SummaryCard`, plus available funds |
| Tap row → ticket pre-filled | ✅ | Opens with **Sell** selected |
| Empty state | ✅ | *"No holdings yet"* + a button to go to the watchlist |
| Persist across restarts | ✅ | Same atomic portfolio document |

### Expected scenarios
| Scenario | How it's handled | Verified by |
|---|---|---|
| A Buy appears in Holdings or updates qty and avg cost | Single `Portfolio` state | `order_rules_test` |
| A Sell to zero removes the holding | `OrderRules.execute` removes the entry | `portfolio_and_holdings_test`: "selling to zero removes the row" |
| P&L updates without re-rendering the whole list | Rows watch their own quote; the list watches only the **order** of symbols | `portfolio_and_holdings_test`: "no rebuild when order is unchanged" |
| Sorted by P&L, order updates as prices move (loss → gain crossover) | `holdingsOrderProvider` recomputes on ticks but returns a `SymbolOrder` with **value equality**, so the list rebuilds only when a row actually moves | `portfolio_and_holdings_test`: "re-sorts live as prices cross" |
| Summary equals the sum of rows at any moment | Summary and rows use the same holdings, the same quote snapshot and exact integer maths | `portfolio_and_holdings_test`: "summary always equals the sum of the rows" |
| All 10 held: smooth scrolling and updates | Lazy `SliverList`, per-row rebuilds, conflated ticks | `app_flow_test`: "every tab renders" |

---

## What we look for: how it is addressed

### Clean, readable code
- Small widgets, each with one job, and doc comments explaining *why*.
- No magic numbers: every tunable lives in `core/config/app_config.dart`.
- `flutter analyze` is clean.

### Sensible architecture and folder structure
- Feature-first, with domain / data / application / presentation layers inside each feature (see [below](#architecture-and-folder-structure)).
- The domain is pure Dart (`OrderRules`, `Money`), so it is trivially testable.

### Correct realtime behaviour under load
- One feed, per-symbol subscriptions, conflation at ~30 Hz, value-equality sort order and `autoDispose` cleanup.
- At 200 ticks/s the UI still does at most ~30 updates per second per stock.

### Money / decimal handling
- `Money` stores **integer paise**. Doubles never touch money: parsing goes string → int and formatting goes int → string, with Indian grouping (`₹12,34,567.80`).
- Percentages are integer **basis points** (e.g. 51 bp = `+0.51%`).
- Division is the only lossy step. It is explicit (`dividedBy`, `scaled`, `percentOf`), rounds half away from zero, and uses `BigInt` intermediates so values can't overflow.
- Holdings store the exact **total invested**, not an average price. Average cost is derived and rounded only for display, so repeated buys never drift.
- A partial sell scales cost basis pro rata, which keeps the average cost unchanged.
- Feed prices are integer paise on the **₹0.05 tick grid**.

### Error and edge-case handling
- Quantity: empty, zero, negative, fractional, non-numeric, overflow-length input and the per-order limit.
- Trading checks: insufficient funds, insufficient holdings, paused feed and double submit.
- Persistence: a failed write is rolled back (state is only published after a successful save); corrupt saved data falls back to defaults instead of crashing; unknown or duplicate symbols in saved data are dropped.
- Watchlist names: empty, too long, duplicate, and the maximum number of watchlists.
- Unknown symbol in the ticket URL shows a friendly error screen.
- Responsive layouts: long text ellipsizes or scales down instead of overflowing (covered by a widget test).

### Thoughtful UI for dense data
- Zerodha Kite-inspired, clean layout with light and dark themes.
- **Tabular figures** keep digits from shifting as prices tick.
- Colour is used consistently: green/red for P&L, blue/orange for Buy/Sell.
- Data aids: day-range bars, a breadth bar, a live feed-health strip and a 3-line holdings row.
- The ticket shows projected value, funds after the order and estimated realised P&L.
- Empty states everywhere; the LIVE pulse respects the OS reduced-motion setting.

### Clear commit history
One commit per layer or feature: core → market feed → UI → watchlist → portfolio → orders → holdings → app shell → docs. See `git log --oneline`.

---

## Architecture and folder structure

```
lib/
├── main.dart                         # bootstrap: warm SharedPreferences, ProviderScope
├── app/
│   ├── app.dart                      # MaterialApp.router, themes
│   ├── router.dart                   # go_router: 5-tab shell + /ticket + /order routes
│   ├── shell.dart                    # bottom NavigationBar
│   └── theme/app_theme.dart          # Kite-style theme + TradeColors extension
├── core/
│   ├── config/app_config.dart        # tick rate, wallet, limits
│   ├── money/money.dart              # Money (paise) + BasisPoints
│   ├── formatting/formatters.dart    # ₹ / % / qty formatting (no doubles)
│   └── persistence/key_value_store.dart  # KeyValueStore + JsonDocument
├── features/
│   ├── market/
│   │   ├── domain/        stock.dart (10 instruments), quote.dart
│   │   ├── data/          market_data_feed.dart (interface), mock_market_data_feed.dart
│   │   ├── application/   market_providers.dart (quoteProvider, feed settings/stats)
│   │   └── presentation/  market_screen.dart, widgets/ (LivePriceCell, FeedStatusBar)
│   ├── watchlist/
│   │   ├── domain/ data/ application/ presentation/   # screen, picker, dialogs
│   ├── portfolio/
│   │   ├── domain/        portfolio.dart (Portfolio/Holding/Order), order_rules.dart
│   │   ├── data/          portfolio_repository.dart
│   │   ├── application/   portfolio_controller.dart, holdings_providers.dart
│   │   └── presentation/  holdings_screen.dart
│   ├── orders/presentation/   order_ticket_screen.dart, order_confirmation_screen.dart, orders_screen.dart
│   └── settings/              profile screen: feed controls, theme, perf overlay, reset
└── shared/widgets/            PriceFlash, EmptyState, ChangeText, LabeledValue…
test/                          mirrors lib/ + helpers/fake_feed.dart (deterministic feed)
```

**Data flow:**

```
MockMarketDataFeed ──(conflated per-symbol streams)──► quoteProvider(symbol)
                                                          ├─► LivePriceCell / Market rows
                                                          ├─► Ticket (live LTP + validation)
                                                          └─► HoldingRow, holdingsOrderProvider, holdingsSummaryProvider

UI action ─► Controller (Watchlist / Portfolio) ─► pure domain rules ─► Repository (persist) ─► new immutable state
```

## Mock market-data feed design
`lib/features/market/data/mock_market_data_feed.dart`

- **Price model:** a random walk with mild mean reversion toward a per-day fair value, and an opening gap of up to ±1%.
- **Exchange realism:** prices snap to the **₹0.05 tick**; a **±10% circuit band** applies around the previous close; open, high and low are tracked.
- **Rate-independent volatility:** per-tick σ scales by `1/√rate`, so a faster feed gives more frequent updates, not crazier prices.
- **Jittered arrivals:** each stock has its own random phase and jitter, so stocks don't tick in lockstep.
- **Conflation:** ticks are generated at the configured rate and published every 33 ms. Each batch sends only the latest price per stock, and only if it changed.
- **Monotonic `sequence` per quote:** guarantees ordering and drives the flash.
- **Stats stream:** measured ticks/s and published updates/s, shown in the UI.
- **Swappable:** the app depends only on the `MarketDataFeed` interface, so a websocket feed could replace it without UI changes. Tests use a deterministic `FakeFeed`.

## Tests

```bash
flutter test   # 36 tests, all passing
```

| File | Covers |
|---|---|
| `test/core/money_test.dart` | no float drift, parse, rounding, BigInt overflow safety, Indian formatting |
| `test/features/market/mock_market_data_feed_test.dart` | tick grid, circuit band, conflation (≤ 1 update/stock/batch), per-symbol isolation, sequence and direction |
| `test/features/portfolio/order_rules_test.dart` | quantity edge cases, funds and holdings checks, exact average price, sell-to-zero, JSON round trip |
| `test/features/portfolio/portfolio_and_holdings_test.dart` | execution at the LTP at submit, restart persistence, failed-write rollback, paused feed, live re-sort, no rebuild when order unchanged, summary = Σ rows, autoDispose |
| `test/features/watchlist/watchlist_controller_test.dart` | CRUD, name validation, reorder, restart persistence, corrupt-data fallback |
| `test/widget/app_flow_test.dart` | live row update → ticket, inline errors, projected value follows ticks, successful buy, every tab renders, empty state |

## LLM usage
As the assignment allows, an LLM (Claude) was used as a coding assistant to build this project.

## Assumptions and trade-offs
- **Market orders only.** Orders fill instantly at the LTP. There's no order book, limit orders, partial fills or brokerage/taxes.
- **SharedPreferences** stores small JSON documents and is enough for this scope. A production app would move order history to SQLite (e.g. drift); the `KeyValueStore` and repository seams keep that change local.
- **Maximum 1,00,000 shares per order**, as an exchange "freeze quantity"-style guard.
- **Riverpod 2.6** was chosen for its stable, widely known API.

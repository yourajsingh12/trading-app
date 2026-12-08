import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/money/money.dart';
import '../../market/application/market_providers.dart';
import '../domain/portfolio.dart';
import 'portfolio_controller.dart';

enum HoldingsSortField {
  pnl('P&L'),
  symbol('Symbol'),
  currentValue('Current value');

  const HoldingsSortField(this.label);
  final String label;
}

@immutable
class HoldingsSort {
  const HoldingsSort(this.field, {required this.descending});
  static const initial = HoldingsSort(HoldingsSortField.pnl, descending: true);

  final HoldingsSortField field;
  final bool descending;

  @override
  bool operator ==(Object other) =>
      other is HoldingsSort && other.field == field && other.descending == descending;

  @override
  int get hashCode => Object.hash(field, descending);
}

final holdingsSortProvider = StateProvider<HoldingsSort>((_) => HoldingsSort.initial);

/// A list of symbols with *value* equality, so the list widget is only
/// rebuilt when the order actually changes — not on every tick.
@immutable
class SymbolOrder {
  const SymbolOrder(this.symbols);
  final List<String> symbols;

  @override
  bool operator ==(Object other) => other is SymbolOrder && listEquals(other.symbols, symbols);

  @override
  int get hashCode => Object.hashAll(symbols);
}

/// Display order of holdings.
///
/// Recomputed on every tick of any held stock (it must be, to re-sort live
/// by P&L), but because [SymbolOrder] has value equality, dependants are
/// notified only when a row actually moves — e.g. when one crosses from loss
/// to gain past its neighbour.
final holdingsOrderProvider = Provider.autoDispose<SymbolOrder>((ref) {
  final holdings = ref.watch(portfolioControllerProvider.select((p) => p.holdings));
  final sort = ref.watch(holdingsSortProvider);

  final list = holdings.values.toList();

  // Only price-based sorts subscribe to ticks; sorting by symbol doesn't.
  final key = <String, Money>{
    if (sort.field != HoldingsSortField.symbol)
      for (final h in list)
        h.symbol: switch (sort.field) {
          HoldingsSortField.pnl => h.pnl(ref.watch(quoteProvider(h.symbol)).ltp),
          _ => h.currentValue(ref.watch(quoteProvider(h.symbol)).ltp),
        },
  };
  int cmp(Holding a, Holding b) => sort.field == HoldingsSortField.symbol
      ? a.symbol.compareTo(b.symbol)
      : key[a.symbol]!.compareTo(key[b.symbol]!);

  list.sort((a, b) {
    final c = sort.descending ? cmp(b, a) : cmp(a, b);
    return c != 0 ? c : a.symbol.compareTo(b.symbol); // stable tie-break
  });
  return SymbolOrder(List.unmodifiable([for (final h in list) h.symbol]));
});

@immutable
class PortfolioSummary {
  const PortfolioSummary({required this.invested, required this.currentValue});
  final Money invested;
  final Money currentValue;

  Money get pnl => currentValue - invested;
  BasisPoints get pnlPercent => pnl.percentOf(invested);
}

/// Aggregates computed from the *same* holdings and quote snapshots that the
/// rows use, with exact integer maths, so the totals always equal the sum
/// of the rows.
final holdingsSummaryProvider = Provider.autoDispose<PortfolioSummary>((ref) {
  final holdings = ref.watch(portfolioControllerProvider.select((p) => p.holdings));
  var invested = Money.zero;
  var current = Money.zero;
  for (final h in holdings.values) {
    invested += h.invested;
    current += h.currentValue(ref.watch(quoteProvider(h.symbol)).ltp);
  }
  return PortfolioSummary(invested: invested, currentValue: current);
});

import 'package:flutter/foundation.dart';

import '../../market/domain/stock.dart';

@immutable
class Watchlist {
  const Watchlist({required this.id, required this.name, required this.symbols});

  final String id;
  final String name;

  /// Ordered, unique symbols. Order is user-defined (drag to reorder).
  final List<String> symbols;

  bool contains(String symbol) => symbols.contains(symbol);

  Watchlist copyWith({String? name, List<String>? symbols}) => Watchlist(
        id: id,
        name: name ?? this.name,
        symbols: List.unmodifiable(symbols ?? this.symbols),
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'symbols': symbols};

  /// Defensive decoding: unknown or duplicate symbols are dropped rather than
  /// crashing on data written by an older/newer build.
  factory Watchlist.fromJson(Map<String, dynamic> json) {
    final seen = <String>{};
    final symbols = [
      for (final s in (json['symbols'] as List? ?? const []).whereType<String>())
        if (Instruments.isKnown(s) && seen.add(s)) s,
    ];
    return Watchlist(
      id: json['id'] as String,
      name: json['name'] as String,
      symbols: List.unmodifiable(symbols),
    );
  }
}

@immutable
class WatchlistsState {
  const WatchlistsState({required this.lists, required this.activeId});

  final List<Watchlist> lists;
  final String? activeId;

  Watchlist? get active {
    for (final w in lists) {
      if (w.id == activeId) return w;
    }
    return lists.isEmpty ? null : lists.first;
  }

  Watchlist? byId(String id) {
    for (final w in lists) {
      if (w.id == id) return w;
    }
    return null;
  }

  WatchlistsState copyWith({List<Watchlist>? lists, String? activeId}) => WatchlistsState(
        lists: List.unmodifiable(lists ?? this.lists),
        activeId: activeId ?? this.activeId,
      );

  Map<String, dynamic> toJson() => {
        'version': 1,
        'activeId': activeId,
        'lists': [for (final w in lists) w.toJson()],
      };

  factory WatchlistsState.fromJson(Map<String, dynamic> json) => WatchlistsState(
        lists: List.unmodifiable([
          for (final w in (json['lists'] as List? ?? const []))
            Watchlist.fromJson(w as Map<String, dynamic>),
        ]),
        activeId: json['activeId'] as String?,
      );

  /// First-launch content so the app isn't empty on day one.
  static WatchlistsState seed() => const WatchlistsState(
        lists: [
          Watchlist(id: 'default', name: 'Watchlist 1', symbols: ['RELIANCE', 'TCS', 'HDFCBANK', 'INFY', 'ITC']),
          Watchlist(id: 'banks', name: 'Banks', symbols: ['HDFCBANK', 'ICICIBANK', 'SBIN', 'AXISBANK']),
        ],
        activeId: 'default',
      );
}

/// A user-facing validation failure (shown verbatim in the UI).
class WatchlistException implements Exception {
  const WatchlistException(this.message);
  final String message;
  @override
  String toString() => message;
}

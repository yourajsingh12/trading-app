import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../market/domain/stock.dart';
import '../data/watchlist_repository.dart';
import '../domain/watchlist.dart';

final watchlistControllerProvider =
    NotifierProvider<WatchlistController, WatchlistsState>(WatchlistController.new);

/// All watchlist mutations go through here. Every mutation produces a new
/// immutable state and is persisted immediately.
///
/// Validation failures throw [WatchlistException] with a user-facing message.
class WatchlistController extends Notifier<WatchlistsState> {
  WatchlistRepository get _repo => ref.read(watchlistRepositoryProvider);
  int _idCounter = 0;

  @override
  WatchlistsState build() => ref.watch(watchlistRepositoryProvider).load();

  // --- Lists -----------------------------------------------------------------

  Watchlist create(String rawName) {
    if (state.lists.length >= AppConfig.maxWatchlists) {
      throw const WatchlistException('You can have at most ${AppConfig.maxWatchlists} watchlists');
    }
    final name = _validateName(rawName);
    final list = Watchlist(
      id: '${DateTime.now().microsecondsSinceEpoch}-${_idCounter++}',
      name: name,
      symbols: const [],
    );
    _commit(state.copyWith(lists: [...state.lists, list], activeId: list.id));
    return list;
  }

  void rename(String id, String rawName) {
    final list = _require(id);
    final name = _validateName(rawName, ignoreId: id);
    _replace(list.copyWith(name: name));
  }

  void delete(String id) {
    _require(id);
    final remaining = [for (final w in state.lists) if (w.id != id) w];
    final activeId = state.activeId == id
        ? (remaining.isEmpty ? null : remaining.first.id)
        : state.activeId;
    _commit(WatchlistsState(lists: List.unmodifiable(remaining), activeId: activeId));
  }

  void select(String id) {
    _require(id);
    if (state.activeId == id) return;
    _commit(state.copyWith(activeId: id));
  }

  // --- Stocks ----------------------------------------------------------------

  void addSymbol(String id, String symbol) {
    final list = _require(id);
    if (!Instruments.isKnown(symbol)) throw WatchlistException('Unknown stock $symbol');
    if (list.contains(symbol)) return; // idempotent
    _replace(list.copyWith(symbols: [...list.symbols, symbol]));
  }

  /// Re-inserts at a position (used by "Undo" after a swipe-to-remove).
  void insertSymbol(String id, String symbol, int index) {
    final list = _require(id);
    if (list.contains(symbol) || !Instruments.isKnown(symbol)) return;
    final symbols = [...list.symbols]..insert(index.clamp(0, list.symbols.length), symbol);
    _replace(list.copyWith(symbols: symbols));
  }

  void removeSymbol(String id, String symbol) {
    final list = _require(id);
    if (!list.contains(symbol)) return;
    _replace(list.copyWith(symbols: [for (final s in list.symbols) if (s != symbol) s]));
  }

  /// [newIndex] follows [ReorderableListView] semantics: it is the index
  /// *before* the item at [oldIndex] is removed.
  void reorder(String id, int oldIndex, int newIndex) {
    final list = _require(id);
    final n = list.symbols.length;
    if (oldIndex < 0 || oldIndex >= n || newIndex < 0 || newIndex > n) return;
    final target = newIndex > oldIndex ? newIndex - 1 : newIndex;
    if (target == oldIndex) return;
    final symbols = [...list.symbols];
    final moved = symbols.removeAt(oldIndex);
    symbols.insert(target, moved);
    _replace(list.copyWith(symbols: symbols));
  }

  /// Restores the first-launch state (used by "Reset app data").
  void resetToSeed() => _commit(WatchlistsState.seed());

  // --- Internals -------------------------------------------------------------

  String _validateName(String raw, {String? ignoreId}) {
    final name = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty) throw const WatchlistException('Name cannot be empty');
    if (name.length > AppConfig.maxWatchlistNameLength) {
      throw const WatchlistException(
          'Name must be at most ${AppConfig.maxWatchlistNameLength} characters');
    }
    final clash = state.lists.any(
      (w) => w.id != ignoreId && w.name.toLowerCase() == name.toLowerCase(),
    );
    if (clash) throw WatchlistException('A watchlist named "$name" already exists');
    return name;
  }

  Watchlist _require(String id) =>
      state.byId(id) ?? (throw const WatchlistException('Watchlist no longer exists'));

  void _replace(Watchlist updated) {
    _commit(state.copyWith(lists: [for (final w in state.lists) w.id == updated.id ? updated : w]));
  }

  void _commit(WatchlistsState next) {
    state = next;
    unawaited(_repo.save(next).catchError((Object e, StackTrace st) {
      // State remains correct in memory; surface in logs. A production app
      // would report this to crash analytics and retry.
      debugPrint('Failed to persist watchlists: $e\n$st');
    }));
  }
}

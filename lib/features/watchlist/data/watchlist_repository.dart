import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/persistence/key_value_store.dart';
import '../domain/watchlist.dart';

class WatchlistRepository {
  WatchlistRepository(KeyValueStore store)
      : _doc = JsonDocument<WatchlistsState>(
          store: store,
          key: 'watchlists.v1',
          decode: WatchlistsState.fromJson,
          encode: (s) => s.toJson(),
        );

  final JsonDocument<WatchlistsState> _doc;

  /// Returns the saved watchlists, or the first-launch seed when nothing (or
  /// nothing readable) has been saved yet.
  WatchlistsState load() => _doc.read() ?? WatchlistsState.seed();

  Future<void> save(WatchlistsState state) => _doc.write(state);

  Future<void> clear() => _doc.clear();
}

final watchlistRepositoryProvider = Provider<WatchlistRepository>(
  (ref) => WatchlistRepository(ref.watch(keyValueStoreProvider)),
);

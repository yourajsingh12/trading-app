import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/persistence/key_value_store.dart';
import 'package:trading_app/features/watchlist/application/watchlist_controller.dart';
import 'package:trading_app/features/watchlist/domain/watchlist.dart';

void main() {
  late InMemoryStore store;

  ProviderContainer makeContainer() {
    final c = ProviderContainer(overrides: [keyValueStoreProvider.overrideWithValue(store)]);
    addTearDown(c.dispose);
    return c;
  }

  setUp(() => store = InMemoryStore());

  test('first launch is seeded', () {
    final s = makeContainer().read(watchlistControllerProvider);
    expect(s.lists, isNotEmpty);
    expect(s.active, isNotNull);
  });

  test('create / rename / delete with validation', () {
    final c = makeContainer();
    final ctl = c.read(watchlistControllerProvider.notifier);

    final w = ctl.create('  Tech   picks ');
    expect(w.name, 'Tech picks'); // trimmed & whitespace collapsed
    expect(c.read(watchlistControllerProvider).activeId, w.id);

    expect(() => ctl.create(''), throwsA(isA<WatchlistException>()));
    expect(() => ctl.create('tech PICKS'), throwsA(isA<WatchlistException>())); // dup, case-insensitive
    expect(() => ctl.create('x' * 50), throwsA(isA<WatchlistException>()));

    ctl.rename(w.id, 'IT');
    expect(c.read(watchlistControllerProvider).byId(w.id)!.name, 'IT');
    ctl.rename(w.id, 'it'); // renaming to itself (different case) is fine

    ctl.delete(w.id);
    expect(c.read(watchlistControllerProvider).byId(w.id), isNull);
    expect(c.read(watchlistControllerProvider).active, isNotNull);
  });

  test('deleting every list leaves an empty, valid state', () {
    final c = makeContainer();
    final ctl = c.read(watchlistControllerProvider.notifier);
    for (final w in [...c.read(watchlistControllerProvider).lists]) {
      ctl.delete(w.id);
    }
    expect(c.read(watchlistControllerProvider).lists, isEmpty);
    expect(c.read(watchlistControllerProvider).active, isNull);
  });

  test('add / remove / reorder stocks, and everything persists across restart', () {
    final c1 = makeContainer();
    final ctl = c1.read(watchlistControllerProvider.notifier);
    final w = ctl.create('Mine');
    ctl.addSymbol(w.id, 'TCS');
    ctl.addSymbol(w.id, 'INFY');
    ctl.addSymbol(w.id, 'SBIN');
    ctl.addSymbol(w.id, 'TCS'); // duplicate ignored
    expect(() => ctl.addSymbol(w.id, 'FAKE'), throwsA(isA<WatchlistException>()));

    ctl.reorder(w.id, 2, 0); // move SBIN to top (ReorderableListView semantics)
    expect(c1.read(watchlistControllerProvider).byId(w.id)!.symbols, ['SBIN', 'TCS', 'INFY']);
    ctl.reorder(w.id, 0, 3); // move SBIN to the end
    expect(c1.read(watchlistControllerProvider).byId(w.id)!.symbols, ['TCS', 'INFY', 'SBIN']);

    ctl.removeSymbol(w.id, 'INFY');

    // "Restart": brand new container reading the same store.
    final c2 = makeContainer();
    final restored = c2.read(watchlistControllerProvider);
    expect(restored.byId(w.id)!.symbols, ['TCS', 'SBIN']);
    expect(restored.activeId, w.id);
  });

  test('corrupt persisted data falls back to seed instead of crashing', () {
    store.data['watchlists.v1'] = '{not json';
    final s = makeContainer().read(watchlistControllerProvider);
    expect(s.lists, isNotEmpty);
  });
}

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/persistence/key_value_store.dart';
import '../domain/portfolio.dart';

class PortfolioRepository {
  PortfolioRepository(KeyValueStore store)
      : _doc = JsonDocument<Portfolio>(
          store: store,
          key: 'portfolio.v1',
          decode: Portfolio.fromJson,
          encode: (p) => p.toJson(),
        );

  final JsonDocument<Portfolio> _doc;

  Portfolio load() => _doc.read() ?? Portfolio.initial(AppConfig.initialWalletBalance);

  /// Wallet, holdings and order history are written together in a single
  /// key, so a trade is either fully persisted or not at all.
  Future<void> save(Portfolio p) => _doc.write(p);
}

final portfolioRepositoryProvider = Provider<PortfolioRepository>(
  (ref) => PortfolioRepository(ref.watch(keyValueStoreProvider)),
);

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Minimal persistence abstraction used by every repository.
///
/// Reads are synchronous (backed by an in-memory cache that is warmed at
/// startup) so that state can be restored before the first frame; writes are
/// asynchronous and durable.
abstract interface class KeyValueStore {
  String? readString(String key);
  Future<void> writeString(String key, String value);
  Future<void> remove(String key);
}

class SharedPreferencesStore implements KeyValueStore {
  SharedPreferencesStore(this._prefs);
  final SharedPreferences _prefs;

  @override
  String? readString(String key) => _prefs.getString(key);

  @override
  Future<void> writeString(String key, String value) async {
    final ok = await _prefs.setString(key, value);
    if (!ok) throw StorageException('Failed to persist "$key"');
  }

  @override
  Future<void> remove(String key) => _prefs.remove(key);
}

/// In-memory store for tests.
class InMemoryStore implements KeyValueStore {
  InMemoryStore([Map<String, String>? seed]) : data = {...?seed};
  final Map<String, String> data;

  @override
  String? readString(String key) => data[key];

  @override
  Future<void> writeString(String key, String value) async => data[key] = value;

  @override
  Future<void> remove(String key) async => data.remove(key);
}

class StorageException implements Exception {
  StorageException(this.message);
  final String message;
  @override
  String toString() => 'StorageException: $message';
}

/// Helper for repositories that store a single JSON document under one key.
///
/// Keeping related data in one document (e.g. wallet + holdings + orders)
/// means a trade is persisted atomically: there is no window where the
/// balance is debited but the holding is not yet written.
class JsonDocument<T> {
  JsonDocument({
    required this.store,
    required this.key,
    required this.decode,
    required this.encode,
  });

  final KeyValueStore store;
  final String key;
  final T Function(Map<String, dynamic> json) decode;
  final Map<String, dynamic> Function(T value) encode;

  /// Returns `null` when nothing is stored *or* the stored data is corrupt —
  /// corrupt data is logged and ignored rather than crashing the app.
  T? read() {
    final raw = store.readString(key);
    if (raw == null) return null;
    try {
      return decode(jsonDecode(raw) as Map<String, dynamic>);
    } catch (e, st) {
      debugPrint('[$key] discarding unreadable persisted data: $e\n$st');
      return null;
    }
  }

  Future<void> write(T value) => store.writeString(key, jsonEncode(encode(value)));

  Future<void> clear() => store.remove(key);
}

/// Overridden in `main()` with the real, pre-warmed store.
final keyValueStoreProvider = Provider<KeyValueStore>(
  (ref) => throw UnimplementedError('keyValueStoreProvider must be overridden'),
);

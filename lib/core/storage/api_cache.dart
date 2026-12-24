import 'package:hive/hive.dart';

class CachedPayload {
  final String payload;
  final DateTime timestamp;

  const CachedPayload({required this.payload, required this.timestamp});

  Duration get age => DateTime.now().difference(timestamp);
}

/// Thin wrapper around the Hive `api_cache` box.
/// Stores the last successful raw response per layer endpoint.
class ApiCache {
  static const String _boxName = 'api_cache';
  static const Duration retention = Duration(days: 7);

  Box get _box => Hive.box(_boxName);

  Future<void> put(String key, String rawPayload) async {
    await _box.put(key, {
      'payload': rawPayload,
      'ts': DateTime.now().millisecondsSinceEpoch,
    });
  }

  CachedPayload? get(String key) {
    final raw = _box.get(key);
    if (raw is! Map) return null;

    final payload = raw['payload'] as String?;
    final ts = raw['ts'] as int?;
    if (payload == null || ts == null) return null;

    final timestamp = DateTime.fromMillisecondsSinceEpoch(ts);
    if (DateTime.now().difference(timestamp) > retention) {
      _box.delete(key);
      return null;
    }
    return CachedPayload(payload: payload, timestamp: timestamp);
  }

  Future<void> clear(String key) => _box.delete(key);
}
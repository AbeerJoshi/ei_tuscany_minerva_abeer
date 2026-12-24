import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/dio_client.dart';
import '../../core/storage/api_cache.dart';
import 'seismic_event.dart';

const String kUsgsEndpoint =
    'https://earthquake.usgs.gov/earthquakes/feed/v1.0/summary/all_day.geojson';
const String kUsgsCacheKey = 'usgs_all_day';

final dioProvider = Provider<Dio>((ref) => createDioClient());

final apiCacheProvider = Provider<ApiCache>((ref) => ApiCache());

class SeismicState {
  final List<SeismicEvent> events;
  final bool isStale;
  final DateTime? lastUpdated;
  final String? error;
  final bool isLoading;

  const SeismicState({
    this.events = const [],
    this.isStale = false,
    this.lastUpdated,
    this.error,
    this.isLoading = false,
  });

  SeismicState copyWith({
    List<SeismicEvent>? events,
    bool? isStale,
    DateTime? lastUpdated,
    String? error,
    bool? isLoading,
  }) {
    return SeismicState(
      events: events ?? this.events,
      isStale: isStale ?? this.isStale,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      error: error ?? this.error,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class SeismicNotifier extends StateNotifier<SeismicState> {
  final Dio _dio;
  final ApiCache _cache;
  Timer? _timer;
  bool _inFlight = false;

  SeismicNotifier(this._dio, this._cache)
      : super(const SeismicState(isLoading: true));

  void start() {
    _loadFromCacheIfAvailable();
    _poll();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => _poll());
  }

  void _loadFromCacheIfAvailable() {
    final cached = _cache.get(kUsgsCacheKey);
    if (cached == null) return;

    try {
      final decoded = jsonDecode(cached.payload) as Map<String, dynamic>;
      final events = SeismicEvent.parseCollection(decoded);
      state = state.copyWith(
        events: events,
        isStale: true,
        lastUpdated: cached.timestamp,
        isLoading: false,
      );
    } catch (_) {
      // Corrupt cache — ignore, next poll will replace it.
    }
  }

  Future<void> _poll() async {
    if (_inFlight) return;
    _inFlight = true;

    try {
      final response = await _dio.get<String>(
        kUsgsEndpoint,
        options: Options(responseType: ResponseType.plain),
      );

      final body = response.data;
      if (body == null) throw const FormatException('Empty USGS response');

      final decoded = jsonDecode(body) as Map<String, dynamic>;
      final events = SeismicEvent.parseCollection(decoded);

      await _cache.put(kUsgsCacheKey, body);

      state = SeismicState(
        events: events,
        isStale: false,
        lastUpdated: DateTime.now(),
        error: null,
        isLoading: false,
      );
    } catch (e) {
      final cached = _cache.get(kUsgsCacheKey);
      if (cached != null && state.events.isEmpty) {
        try {
          final decoded = jsonDecode(cached.payload) as Map<String, dynamic>;
          final events = SeismicEvent.parseCollection(decoded);
          state = state.copyWith(
            events: events,
            isStale: true,
            lastUpdated: cached.timestamp,
            error: e.toString(),
            isLoading: false,
          );
        } catch (_) {
          state = state.copyWith(
            error: e.toString(),
            isLoading: false,
          );
        }
      } else {
        state = state.copyWith(
          isStale: true,
          error: e.toString(),
          isLoading: false,
        );
      }
    } finally {
      _inFlight = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

final seismicProvider =
    StateNotifierProvider<SeismicNotifier, SeismicState>((ref) {
  final notifier = SeismicNotifier(
    ref.watch(dioProvider),
    ref.watch(apiCacheProvider),
  );
  notifier.start();
  return notifier;
});
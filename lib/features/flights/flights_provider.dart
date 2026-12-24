import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_config.dart';
import '../../core/storage/api_cache.dart';
import '../seismic/seismic_provider.dart' show dioProvider, apiCacheProvider;
import 'flight_entity.dart';

const String kOpenSkyEndpoint =
    'https://opensky-network.org/api/states/all';
const String kOpenSkyCacheKey = 'opensky_states_all';

class FlightsState {
  final List<FlightEntity> flights;
  final bool isStale;
  final DateTime? lastUpdated;
  final String? error;
  final bool isLoading;

  const FlightsState({
    this.flights = const [],
    this.isStale = false,
    this.lastUpdated,
    this.error,
    this.isLoading = false,
  });

  FlightsState copyWith({
    List<FlightEntity>? flights,
    bool? isStale,
    DateTime? lastUpdated,
    String? error,
    bool? isLoading,
  }) {
    return FlightsState(
      flights: flights ?? this.flights,
      isStale: isStale ?? this.isStale,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      error: error ?? this.error,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class FlightsNotifier extends StateNotifier<FlightsState> {
  final Dio _dio;
  final ApiCache _cache;
  Timer? _timer;
  bool _inFlight = false;

  FlightsNotifier(this._dio, this._cache)
      : super(const FlightsState(isLoading: true));

  void start() {
    _loadFromCacheIfAvailable();
    _poll();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _poll());
  }

  void _loadFromCacheIfAvailable() {
    final cached = _cache.get(kOpenSkyCacheKey);
    if (cached == null) return;

    try {
      final flights = parseOpenSkyResponse(cached.payload);
      state = state.copyWith(
        flights: flights,
        isStale: true,
        lastUpdated: cached.timestamp,
        isLoading: false,
      );
    } catch (_) {
      // Corrupt cache — ignore, next poll replaces it.
    }
  }

  Future<void> _poll() async {
    if (_inFlight) return;
    _inFlight = true;

    try {
      final headers = <String, dynamic>{};
      if (AppConfig.hasOpenskyAuth) {
        final basic = '${AppConfig.openskyUser}:${AppConfig.openskyPass}';
        headers['Authorization'] =
            'Basic ${base64Encode(utf8.encode(basic))}';
      }

      final response = await _dio.get<String>(
        kOpenSkyEndpoint,
        options: Options(
          responseType: ResponseType.plain,
          headers: headers,
        ),
      );

      final body = response.data;
      if (body == null) throw const FormatException('Empty OpenSky response');

      // Parse off the UI thread — the states array can be ~3–5 MB of JSON.
      final flights = await Isolate.run(() => parseOpenSkyResponse(body));

      await _cache.put(kOpenSkyCacheKey, body);

      state = FlightsState(
        flights: flights,
        isStale: false,
        lastUpdated: DateTime.now(),
        error: null,
        isLoading: false,
      );
    } catch (e) {
      if (state.flights.isEmpty) {
        final cached = _cache.get(kOpenSkyCacheKey);
        if (cached != null) {
          try {
            final flights = parseOpenSkyResponse(cached.payload);
            state = state.copyWith(
              flights: flights,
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

final flightsProvider =
    StateNotifierProvider<FlightsNotifier, FlightsState>((ref) {
  final notifier = FlightsNotifier(
    ref.watch(dioProvider),
    ref.watch(apiCacheProvider),
  );
  notifier.start();
  return notifier;
});
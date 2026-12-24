import 'dart:async';
import 'dart:isolate';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_config.dart';
import '../../core/storage/api_cache.dart';
import '../seismic/seismic_provider.dart' show dioProvider, apiCacheProvider;
import 'ship_entity.dart';

const String kAishubEndpoint = 'https://data.aishub.net/ws.php';
const String kShipsCacheKey = 'aishub_ships';

class ShipsState {
  final List<ShipEntity> ships;
  final bool isStale;
  final bool isDemo;
  final DateTime? lastUpdated;
  final String? error;
  final bool isLoading;

  const ShipsState({
    this.ships = const [],
    this.isStale = false,
    this.isDemo = false,
    this.lastUpdated,
    this.error,
    this.isLoading = false,
  });

  ShipsState copyWith({
    List<ShipEntity>? ships,
    bool? isStale,
    bool? isDemo,
    DateTime? lastUpdated,
    String? error,
    bool? isLoading,
  }) {
    return ShipsState(
      ships: ships ?? this.ships,
      isStale: isStale ?? this.isStale,
      isDemo: isDemo ?? this.isDemo,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      error: error ?? this.error,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class ShipsNotifier extends StateNotifier<ShipsState> {
  final Dio _dio;
  final ApiCache _cache;
  Timer? _timer;
  bool _inFlight = false;
  int _demoTick = 0;

  ShipsNotifier(this._dio, this._cache)
      : super(const ShipsState(isLoading: true));

  void start() {
    _loadFromCacheIfAvailable();
    _poll();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _poll());
  }

  void _loadFromCacheIfAvailable() {
    if (!AppConfig.hasAishub) return;
    final cached = _cache.get(kShipsCacheKey);
    if (cached == null) return;

    try {
      final ships = parseAishubResponse(cached.payload);
      state = state.copyWith(
        ships: ships,
        isStale: true,
        isDemo: false,
        lastUpdated: cached.timestamp,
        isLoading: false,
      );
    } catch (_) {
      // Ignore corrupt cache.
    }
  }

  Future<void> _poll() async {
    if (_inFlight) return;
    _inFlight = true;

    // Demo mode when no AIS Hub key is configured.
    if (!AppConfig.hasAishub) {
      _demoTick++;
      final demo = generateDemoFleet(_demoTick);
      state = ShipsState(
        ships: demo,
        isStale: false,
        isDemo: true,
        lastUpdated: DateTime.now(),
        error: null,
        isLoading: false,
      );
      _inFlight = false;
      return;
    }

    try {
      final response = await _dio.get<String>(
        kAishubEndpoint,
        queryParameters: {
          'username': AppConfig.aishubKey,
          'format': 1,
          'output': 'json',
          'compress': 0,
        },
        options: Options(responseType: ResponseType.plain),
      );

      final body = response.data;
      if (body == null) throw const FormatException('Empty AISHub response');

      final ships = await Isolate.run(() => parseAishubResponse(body));
      await _cache.put(kShipsCacheKey, body);

      state = ShipsState(
        ships: ships,
        isStale: false,
        isDemo: false,
        lastUpdated: DateTime.now(),
        error: null,
        isLoading: false,
      );
    } catch (e) {
      if (state.ships.isEmpty) {
        final cached = _cache.get(kShipsCacheKey);
        if (cached != null) {
          try {
            final ships = parseAishubResponse(cached.payload);
            state = state.copyWith(
              ships: ships,
              isStale: true,
              isDemo: false,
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

final shipsProvider =
StateNotifierProvider<ShipsNotifier, ShipsState>((ref) {
  final notifier = ShipsNotifier(
    ref.watch(dioProvider),
    ref.watch(apiCacheProvider),
  );
  notifier.start();
  return notifier;
});
import 'dart:async';
import 'dart:isolate';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/api_cache.dart';
import '../seismic/seismic_provider.dart' show dioProvider, apiCacheProvider;
import 'camera_entity.dart';

const String kTflJamCamsEndpoint = 'https://api.tfl.gov.uk/Place/Type/JamCam';
const String kCamerasCacheKey = 'tfl_jamcams';

class CamerasState {
  final List<CameraEntity> cameras;
  final bool isStale;
  final DateTime? lastUpdated;
  final String? error;
  final bool isLoading;

  const CamerasState({
    this.cameras = const [],
    this.isStale = false,
    this.lastUpdated,
    this.error,
    this.isLoading = false,
  });

  CamerasState copyWith({
    List<CameraEntity>? cameras,
    bool? isStale,
    DateTime? lastUpdated,
    String? error,
    bool? isLoading,
  }) {
    return CamerasState(
      cameras: cameras ?? this.cameras,
      isStale: isStale ?? this.isStale,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      error: error ?? this.error,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class CamerasNotifier extends StateNotifier<CamerasState> {
  final Dio _dio;
  final ApiCache _cache;
  Timer? _timer;
  bool _inFlight = false;

  CamerasNotifier(this._dio, this._cache)
      : super(const CamerasState(isLoading: true));

  void start() {
    _loadFromCacheIfAvailable();
    _poll();
    // Camera locations change rarely; 10-minute poll matches wildfire cadence.
    _timer = Timer.periodic(const Duration(minutes: 10), (_) => _poll());
  }

  void _loadFromCacheIfAvailable() {
    final cached = _cache.get(kCamerasCacheKey);
    if (cached == null) return;

    try {
      final cameras = parseTflJamCamsResponse(cached.payload);
      state = state.copyWith(
        cameras: cameras,
        isStale: true,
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

    try {
      final response = await _dio.get<String>(
        kTflJamCamsEndpoint,
        options: Options(responseType: ResponseType.plain),
      );

      final body = response.data;
      if (body == null) throw const FormatException('Empty JamCam response');

      final cameras = await Isolate.run(() => parseTflJamCamsResponse(body));
      await _cache.put(kCamerasCacheKey, body);

      state = CamerasState(
        cameras: cameras,
        isStale: false,
        lastUpdated: DateTime.now(),
        error: null,
        isLoading: false,
      );
    } catch (e) {
      if (state.cameras.isEmpty) {
        final cached = _cache.get(kCamerasCacheKey);
        if (cached != null) {
          try {
            final cameras = parseTflJamCamsResponse(cached.payload);
            state = state.copyWith(
              cameras: cameras,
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

final camerasProvider =
StateNotifierProvider<CamerasNotifier, CamerasState>((ref) {
  final notifier = CamerasNotifier(
    ref.watch(dioProvider),
    ref.watch(apiCacheProvider),
  );
  notifier.start();
  return notifier;
});

/// Currently selected camera ID (set when a marker is tapped on the map).
final selectedCameraIdProvider = StateProvider<String?>((ref) => null);

/// Resolves the selected camera entity from the current camera list.
final selectedCameraProvider = Provider<CameraEntity?>((ref) {
  final id = ref.watch(selectedCameraIdProvider);
  if (id == null) return null;
  final cameras = ref.watch(camerasProvider).cameras;
  for (final c in cameras) {
    if (c.id == id) return c;
  }
  return null;
});
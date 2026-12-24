import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../core/app_config.dart';
import '../../core/app_theme.dart';
import '../../core/layers.dart';
import '../cameras/camera_feed_panel.dart';
import '../cameras/cameras_canvas_layer.dart';
import '../cameras/cameras_provider.dart';
import '../flights/flights_canvas_layer.dart';
import '../flights/flights_provider.dart';
import '../seismic/seismic_provider.dart';
import '../ships/ships_canvas_layer.dart';
import '../ships/ships_provider.dart';
import 'widgets/hud_bottom_bar.dart';
import 'widgets/layer_toggle_panel.dart';

class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  final MapController _mapController = MapController();

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _handleMapTap(TapPosition tapPosition, LatLng point) {
    final activeLayers = ref.read(activeLayersProvider);
    if (!activeLayers.contains(LayerId.cameras)) return;

    final cameras = ref.read(camerasProvider).cameras;
    if (cameras.isEmpty) return;

    // TapPosition.relative is Offset? in flutter_map 6.x.
    final tapOffset = tapPosition.relative;
    if (tapOffset == null) return;

    try {
      final cam = _mapController.camera;

      String? bestId;
      double bestDist = double.infinity;

      for (final c in cameras) {
        final pt = cam.latLngToScreenPoint(LatLng(c.latitude, c.longitude));
        final pos = Offset(pt.x, pt.y);
        final dist = (pos - tapOffset).distance;
        if (dist < bestDist) {
          bestDist = dist;
          bestId = c.id;
        }
      }

      if (bestId != null && bestDist <= 18.0) {
        ref.read(selectedCameraIdProvider.notifier).state = bestId;
      } else {
        ref.read(selectedCameraIdProvider.notifier).state = null;
      }
    } catch (_) {
      // Map camera not attached yet — ignore tap.
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeLayers = ref.watch(activeLayersProvider);
    final seismic = ref.watch(seismicProvider);
    final flights = ref.watch(flightsProvider);
    final ships = ref.watch(shipsProvider);
    final cameras = ref.watch(camerasProvider);
    final selectedCameraId = ref.watch(selectedCameraIdProvider);

    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: const LatLng(20.0, 78.0),
                    initialZoom: 2.6,
                    minZoom: 1.5,
                    maxZoom: 18.0,
                    backgroundColor: AppColors.bg,
                    onTap: _handleMapTap,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: AppConfig.hasStadia
                          ? 'https://tiles.stadiamaps.com/tiles/alidade_smooth_dark/'
                          '{z}/{x}/{y}{r}.png?api_key=${AppConfig.stadiaKey}'
                          : 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.entropyintelligence.tuscany',
                    ),
                    if (activeLayers.contains(LayerId.cameras))
                      CamerasCanvasLayer(
                        cameras: cameras.cameras,
                        selectedCameraId: selectedCameraId,
                      ),
                    if (activeLayers.contains(LayerId.ships))
                      ShipsCanvasLayer(ships: ships.ships),
                    if (activeLayers.contains(LayerId.flights))
                      FlightsCanvasLayer(flights: flights.flights),
                    if (activeLayers.contains(LayerId.seismic))
                      AnimatedBuilder(
                        animation: _pulseController,
                        builder: (context, _) {
                          final pulse = _pulseController.value;
                          return CircleLayer(
                            circles: _buildSeismicCircles(
                              seismic.events,
                              pulse,
                            ),
                          );
                        },
                      ),
                  ],
                ),
                if (!AppConfig.hasStadia)
                  const Positioned(
                    left: 16,
                    bottom: 16,
                    child: _NoStadiaBanner(),
                  ),
                const Positioned(
                  left: 16,
                  top: 16,
                  child: LayerTogglePanel(),
                ),
                if (activeLayers.contains(LayerId.cameras) &&
                    selectedCameraId != null)
                  const Positioned(
                    right: 16,
                    top: 16,
                    child: CameraFeedPanel(),
                  ),
              ],
            ),
          ),
          const HudBottomBar(),
        ],
      ),
    );
  }

  List<CircleMarker> _buildSeismicCircles(
      List<dynamic> events,
      double pulse,
      ) {
    final circles = <CircleMarker>[];
    final haloScale = 1.0 + pulse * 1.2;
    final haloOpacity = (1.0 - pulse).clamp(0.0, 1.0) * 0.55;

    for (final e in events) {
      final lat = e.latitude as double;
      final lon = e.longitude as double;
      final mag = e.magnitude as double;

      final coreRadius = (4.0 + (mag - 2.5) * 6.0).clamp(4.0, 22.0);

      circles.add(
        CircleMarker(
          point: LatLng(lat, lon),
          radius: coreRadius * haloScale,
          color: AppColors.warn.withAlpha((haloOpacity * 255).round()),
          borderStrokeWidth: 0,
        ),
      );

      circles.add(
        CircleMarker(
          point: LatLng(lat, lon),
          radius: coreRadius * 0.55,
          color: AppColors.warn.withAlpha(210),
          borderColor: const Color(0xFFFFF3C4),
          borderStrokeWidth: 1.2,
        ),
      );
    }
    return circles;
  }
}

class _NoStadiaBanner extends StatelessWidget {
  const _NoStadiaBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.panel.withAlpha(235),
        border: Border.all(color: AppColors.warn),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        'STADIA_KEY missing — falling back to light OSM tiles',
        style: AppTheme.mono(size: 11, color: AppColors.warn),
      ),
    );
  }
}
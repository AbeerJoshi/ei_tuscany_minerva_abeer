import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../../core/app_theme.dart';
import 'flight_entity.dart';

/// One custom-painted canvas layer for all flights.
/// Note: FlutterMap wraps each child layer in TranslucentPointer, so this
/// widget must NOT return Positioned (Positioned requires a direct Stack
/// parent). SizedBox.expand fills the viewport constraints instead.
class FlightsCanvasLayer extends StatelessWidget {
  final List<FlightEntity> flights;

  const FlightsCanvasLayer({super.key, required this.flights});

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);

    return IgnorePointer(
      child: SizedBox.expand(
        child: CustomPaint(
          painter: _FlightsPainter(camera: camera, flights: flights),
        ),
      ),
    );
  }
}

class _FlightsPainter extends CustomPainter {
  final MapCamera camera;
  final List<FlightEntity> flights;

  _FlightsPainter({required this.camera, required this.flights});

  @override
  void paint(Canvas canvas, Size size) {
    if (flights.isEmpty) return;

    final bounds = camera.visibleBounds;
    final north = bounds.north;
    final south = bounds.south;
    final west = bounds.west;
    final east = bounds.east;

    // Generous padding around viewport edges so icons don't pop in/out.
    const padDeg = 2.0;
    final latMin = south - padDeg;
    final latMax = north + padDeg;
    final lonMin = west - padDeg;
    final lonMax = east + padDeg;

    final crossesAntimeridian = west > east;

    final fillPaint = Paint()
      ..color = AppColors.accent
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final strokePaint = Paint()
      ..color = AppColors.bg.withAlpha(180)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..isAntiAlias = true;

    final groundPaint = Paint()
      ..color = AppColors.textDim
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    const degToRad = math.pi / 180.0;

    for (final f in flights) {
      final lat = f.latitude;
      final lon = f.longitude;

      // Viewport culling — zero allocations, pure double math.
      if (lat < latMin || lat > latMax) continue;
      if (!crossesAntimeridian) {
        if (lon < lonMin || lon > lonMax) continue;
      } else {
        final inMain = lon >= west - padDeg && lon <= 180;
        final inWrap = lon >= -180 && lon <= east + padDeg;
        if (!inMain && !inWrap) continue;
      }

      // flutter_map 6.2.1: MapCamera.latLngToScreenPoint -> Point<double>.
      final point = camera.latLngToScreenPoint(LatLng(lat, lon));
      final pos = Offset(point.x, point.y);

      // Skip if still outside pixel bounds by a margin.
      if (pos.dx < -20 ||
          pos.dy < -20 ||
          pos.dx > size.width + 20 ||
          pos.dy > size.height + 20) {
        continue;
      }

      if (f.onGround) {
        // Small ground aircraft dot
        canvas.drawCircle(pos, 1.8, groundPaint);
        continue;
      }

      final headingDeg = f.trueTrack ?? 0.0;
      final headingRad = headingDeg * degToRad;

      // Scale icon very slightly by zoom so global view stays readable.
      final scale = (camera.zoom / 4.0).clamp(0.65, 1.35);
      final s = 5.2 * scale;

      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(headingRad);

      // Explicitly use dart:ui Path; latlong2 exports its own Path<LatLng>.
      final path = ui.Path()
        ..moveTo(0, -s)          // nose (north / -y before rotation)
        ..lineTo(s * 0.68, s)    // right wingtip
        ..lineTo(0, s * 0.45)    // tail notch
        ..lineTo(-s * 0.68, s)   // left wingtip
        ..close();

      canvas.drawPath(path, fillPaint);
      canvas.drawPath(path, strokePaint);

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _FlightsPainter oldDelegate) {
    return !identical(oldDelegate.flights, flights) ||
        oldDelegate.camera.center != camera.center ||
        oldDelegate.camera.zoom != camera.zoom ||
        oldDelegate.camera.rotation != camera.rotation ||
        oldDelegate.camera.nonRotatedSize != camera.nonRotatedSize;
  }
}
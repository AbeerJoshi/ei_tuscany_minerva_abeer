import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../../core/app_theme.dart';
import 'ship_entity.dart';

/// Custom-painted canvas layer for all ships.
/// Same constraint as FlightsCanvasLayer: no Positioned directly (FlutterMap
/// wraps children in TranslucentPointer). Use SizedBox.expand.
class ShipsCanvasLayer extends StatelessWidget {
  final List<ShipEntity> ships;

  const ShipsCanvasLayer({super.key, required this.ships});

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);

    return IgnorePointer(
      child: SizedBox.expand(
        child: CustomPaint(
          painter: _ShipsPainter(camera: camera, ships: ships),
        ),
      ),
    );
  }
}

class _ShipsPainter extends CustomPainter {
  final MapCamera camera;
  final List<ShipEntity> ships;

  static const Color _shipColor = Color(0xFF4EA8FF);
  static const Color _shipMuted = Color(0xFF5B7B9A);

  _ShipsPainter({required this.camera, required this.ships});

  @override
  void paint(Canvas canvas, Size size) {
    if (ships.isEmpty) return;

    final bounds = camera.visibleBounds;
    final north = bounds.north;
    final south = bounds.south;
    final west = bounds.west;
    final east = bounds.east;

    const padDeg = 2.0;
    final latMin = south - padDeg;
    final latMax = north + padDeg;
    final lonMin = west - padDeg;
    final lonMax = east + padDeg;

    final crossesAntimeridian = west > east;

    final fillPaint = Paint()
      ..color = _shipColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final strokePaint = Paint()
      ..color = AppColors.bg.withAlpha(170)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..isAntiAlias = true;

    final anchorPaint = Paint()
      ..color = _shipMuted
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    const degToRad = math.pi / 180.0;

    for (final s in ships) {
      final lat = s.latitude;
      final lon = s.longitude;

      if (lat < latMin || lat > latMax) continue;
      if (!crossesAntimeridian) {
        if (lon < lonMin || lon > lonMax) continue;
      } else {
        final inMain = lon >= west - padDeg && lon <= 180;
        final inWrap = lon >= -180 && lon <= east + padDeg;
        if (!inMain && !inWrap) continue;
      }

      final point = camera.latLngToScreenPoint(LatLng(lat, lon));
      final pos = Offset(point.x, point.y);

      if (pos.dx < -20 ||
          pos.dy < -20 ||
          pos.dx > size.width + 20 ||
          pos.dy > size.height + 20) {
        continue;
      }

      // Anchored / moored or very slow vessels: small muted diamond/dot
      if (s.speed < 1.0) {
        canvas.drawCircle(pos, 2.0, anchorPaint);
        continue;
      }

      final headingRad = s.heading * degToRad;
      final scale = (camera.zoom / 4.0).clamp(0.65, 1.3);
      final sLen = 4.6 * scale;

      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(headingRad);

      // Boat / vessel hull shape pointing along heading (-y before rotation)
      final path = ui.Path()
        ..moveTo(0, -sLen)              // bow
        ..lineTo(sLen * 0.55, sLen * 0.65)  // starboard
        ..lineTo(0, sLen * 0.3)         // stern notch
        ..lineTo(-sLen * 0.55, sLen * 0.65) // port
        ..close();

      canvas.drawPath(path, fillPaint);
      canvas.drawPath(path, strokePaint);

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ShipsPainter oldDelegate) {
    return !identical(oldDelegate.ships, ships) ||
        oldDelegate.camera.center != camera.center ||
        oldDelegate.camera.zoom != camera.zoom ||
        oldDelegate.camera.rotation != camera.rotation ||
        oldDelegate.camera.nonRotatedSize != camera.nonRotatedSize;
  }
}
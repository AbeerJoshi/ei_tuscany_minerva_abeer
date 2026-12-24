import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'camera_entity.dart';

/// Custom-painted canvas layer for public camera markers.
class CamerasCanvasLayer extends StatelessWidget {
  final List<CameraEntity> cameras;
  final String? selectedCameraId;

  const CamerasCanvasLayer({
    super.key,
    required this.cameras,
    this.selectedCameraId,
  });

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);

    return IgnorePointer(
      child: SizedBox.expand(
        child: CustomPaint(
          painter: _CamerasPainter(
            camera: camera,
            cameras: cameras,
            selectedCameraId: selectedCameraId,
          ),
        ),
      ),
    );
  }
}

class _CamerasPainter extends CustomPainter {
  final MapCamera camera;
  final List<CameraEntity> cameras;
  final String? selectedCameraId;

  static const Color _camColor = Color(0xFF29D3C2);
  static const Color _camSelected = Color(0xFFFFB020);

  _CamerasPainter({
    required this.camera,
    required this.cameras,
    required this.selectedCameraId,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (cameras.isEmpty) return;

    final bounds = camera.visibleBounds;
    const padDeg = 2.0;
    final latMin = bounds.south - padDeg;
    final latMax = bounds.north + padDeg;
    final lonMin = bounds.west - padDeg;
    final lonMax = bounds.east + padDeg;
    final crossesAntimeridian = bounds.west > bounds.east;

    final fillPaint = Paint()
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..isAntiAlias = true;

    final scale = (camera.zoom / 4.0).clamp(0.75, 1.35);
    final half = 4.2 * scale;

    for (final cam in cameras) {
      final lat = cam.latitude;
      final lon = cam.longitude;

      if (lat < latMin || lat > latMax) continue;
      if (!crossesAntimeridian) {
        if (lon < lonMin || lon > lonMax) continue;
      } else {
        final inMain = lon >= bounds.west - padDeg && lon <= 180;
        final inWrap = lon >= -180 && lon <= bounds.east + padDeg;
        if (!inMain && !inWrap) continue;
      }

      final pt = camera.latLngToScreenPoint(LatLng(lat, lon));
      final pos = Offset(pt.x, pt.y);

      if (pos.dx < -20 ||
          pos.dy < -20 ||
          pos.dx > size.width + 20 ||
          pos.dy > size.height + 20) {
        continue;
      }

      final isSelected = cam.id == selectedCameraId;
      final color = isSelected ? _camSelected : _camColor;

      // Viewfinder square
      final rect = Rect.fromCenter(
        center: pos,
        width: half * 2,
        height: half * 2,
      );

      fillPaint.color = AppColorsBg.cameraBackground.withAlpha(200);
      strokePaint.color = color;

      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(1.5)),
        fillPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(1.5)),
        strokePaint,
      );

      // Center lens dot
      fillPaint.color = color;
      canvas.drawCircle(pos, 1.5 * scale, fillPaint);

      if (isSelected) {
        strokePaint.color = _camSelected.withAlpha(160);
        strokePaint.strokeWidth = 1.5;
        canvas.drawCircle(pos, half * 1.8, strokePaint);
        strokePaint.strokeWidth = 1.0;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CamerasPainter oldDelegate) {
    return !identical(oldDelegate.cameras, cameras) ||
        oldDelegate.selectedCameraId != selectedCameraId ||
        oldDelegate.camera.center != camera.center ||
        oldDelegate.camera.zoom != camera.zoom ||
        oldDelegate.camera.rotation != camera.rotation ||
        oldDelegate.camera.nonRotatedSize != camera.nonRotatedSize;
  }
}

/// Tiny color constant to avoid importing AppColors into low-level paint math.
class AppColorsBg {
  static const Color cameraBackground = Color(0xFF070B10);
}
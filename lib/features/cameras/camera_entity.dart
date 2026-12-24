import 'dart:convert';

/// Plain Dart model for one public camera feed.
class CameraEntity {
  final String id;
  final String name;
  final double latitude;
  final double longitude;
  final String imageUrl;
  final String? videoUrl;
  final String source;

  const CameraEntity({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.imageUrl,
    this.videoUrl,
    this.source = 'TfL JamCam',
  });
}

/// Parses TfL JamCams response:
/// GET https://api.tfl.gov.uk/Place/Type/JamCam
/// Returns a JSON array of Place objects with lat/lon and additionalProperties
/// containing { key: "imageUrl", value: "https://..." } (and optional videoUrl).
List<CameraEntity> parseTflJamCamsResponse(String body) {
  final decoded = jsonDecode(body);
  if (decoded is! List) return const [];

  final out = <CameraEntity>[];

  for (final raw in decoded) {
    if (raw is! Map<String, dynamic>) continue;

    final id = raw['id']?.toString() ?? '';
    if (id.isEmpty) continue;

    final latRaw = raw['lat'];
    final lonRaw = raw['lon'];
    if (latRaw is! num || lonRaw is! num) continue;

    final lat = latRaw.toDouble();
    final lon = lonRaw.toDouble();
    if (lat < -90 || lat > 90 || lon < -180 || lon > 180) continue;

    final name = (raw['commonName'] ?? raw['fullName'] ?? id)
        .toString()
        .trim();

    String? imageUrl;
    String? videoUrl;

    final props = raw['additionalProperties'];
    if (props is List) {
      for (final p in props) {
        if (p is! Map<String, dynamic>) continue;
        final key = p['key']?.toString();
        final value = p['value']?.toString();
        if (value == null || value.isEmpty) continue;

        if (key == 'imageUrl') {
          imageUrl = value;
        } else if (key == 'videoUrl') {
          videoUrl = value;
        }
      }
    }

    if (imageUrl == null || imageUrl.isEmpty) continue;

    out.add(
      CameraEntity(
        id: id,
        name: name.isEmpty ? id : name,
        latitude: lat,
        longitude: lon,
        imageUrl: imageUrl,
        videoUrl: videoUrl,
        source: 'TfL JamCam',
      ),
    );
  }

  return out;
}
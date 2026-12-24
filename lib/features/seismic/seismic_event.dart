class SeismicEvent {
  final String id;
  final double magnitude;
  final double depth;
  final String place;
  final DateTime time;
  final double latitude;
  final double longitude;

  const SeismicEvent({
    required this.id,
    required this.magnitude,
    required this.depth,
    required this.place,
    required this.time,
    required this.latitude,
    required this.longitude,
  });

  /// Parses a USGS GeoJSON FeatureCollection body.
  /// Returns only events with magnitude > 2.5 (spec §4.5).
  static List<SeismicEvent> parseCollection(Map<String, dynamic> json) {
    final features = json['features'];
    if (features is! List) return const [];

    final result = <SeismicEvent>[];

    for (final raw in features) {
      if (raw is! Map<String, dynamic>) continue;

      final id = raw['id'] as String?;
      final properties = raw['properties'];
      final geometry = raw['geometry'];
      if (id == null || properties is! Map || geometry is! Map) continue;

      final magRaw = properties['mag'];
      if (magRaw is! num) continue;
      final mag = magRaw.toDouble();
      if (mag <= 2.5) continue;

      final coords = geometry['coordinates'];
      if (coords is! List || coords.length < 2) continue;

      final lon = (coords[0] as num).toDouble();
      final lat = (coords[1] as num).toDouble();
      final depth = coords.length > 2 ? (coords[2] as num).toDouble() : 0.0;

      final timeMs = properties['time'];
      final time = timeMs is num
          ? DateTime.fromMillisecondsSinceEpoch(timeMs.toInt(), isUtc: true)
          : DateTime.now().toUtc();

      result.add(
        SeismicEvent(
          id: id,
          magnitude: mag,
          depth: depth,
          place: (properties['place'] as String?) ?? 'Unknown location',
          time: time,
          latitude: lat,
          longitude: lon,
        ),
      );
    }

    // Strongest first (nice for inspection and rendering order)
    result.sort((a, b) => b.magnitude.compareTo(a.magnitude));
    return result;
  }
}
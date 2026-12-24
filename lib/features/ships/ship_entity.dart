import 'dart:convert';
import 'dart:math' as math;

/// Plain Dart model for one AIS vessel.
class ShipEntity {
  final String mmsi;
  final String name;
  final String type;
  final double longitude;
  final double latitude;
  final double speed; // knots (SOG)
  final double heading; // degrees 0–360
  final String destination;
  final String eta;

  const ShipEntity({
    required this.mmsi,
    required this.name,
    required this.type,
    required this.longitude,
    required this.latitude,
    required this.speed,
    required this.heading,
    required this.destination,
    required this.eta,
  });

  ShipEntity copyWith({
    double? longitude,
    double? latitude,
    double? speed,
    double? heading,
  }) {
    return ShipEntity(
      mmsi: mmsi,
      name: name,
      type: type,
      longitude: longitude ?? this.longitude,
      latitude: latitude ?? this.latitude,
      speed: speed ?? this.speed,
      heading: heading ?? this.heading,
      destination: destination,
      eta: eta,
    );
  }
}

/// Parses AIS Hub JSON response.
/// Endpoint: https://data.aishub.net/ws.php?username=<KEY>&format=1&output=json&compress=0
/// AIS Hub returns a 2-element array: [metadata, vessels].
/// Each vessel in format=1 is a positional array:
/// [0] MMSI, [1] TIME, [2] LON, [3] LAT, [4] SOG, [5] COG, [6] HEADING,
/// [7] ROT, [8] NAVSTAT, [9] IMO, [10] NAME, [11] CALLSIGN, [12] TYPE,
/// [13..16] A,B,C,D, [17] DRAUGHT, [18] DEST, [19] ETA
List<ShipEntity> parseAishubResponse(String body) {
  final decoded = jsonDecode(body);
  if (decoded is! List || decoded.length < 2) return const [];

  final rawVessels = decoded[1];
  if (rawVessels is! List) return const [];

  final out = <ShipEntity>[];

  for (final raw in rawVessels) {
    // Positional array format (standard AISHub format=1)
    if (raw is List && raw.length >= 11) {
      final lonRaw = raw[2];
      final latRaw = raw[3];
      if (lonRaw is! num || latRaw is! num) continue;

      final lon = lonRaw.toDouble();
      final lat = latRaw.toDouble();
      if (lon < -180 || lon > 180 || lat < -90 || lat > 90) continue;
      if (lon == 0 && lat == 0) continue;

      final mmsi = raw[0].toString();
      final sog = raw[4] is num ? (raw[4] as num).toDouble() : 0.0;
      final cog = raw[5] is num ? (raw[5] as num).toDouble() : 0.0;
      final headingRaw = raw[6];
      final heading = (headingRaw is num && headingRaw >= 0)
          ? headingRaw.toDouble()
          : cog;

      final name = (raw.length > 10 && raw[10] is String)
          ? (raw[10] as String).trim()
          : 'MMSI $mmsi';
      final typeRaw = raw.length > 12 ? raw[12] : null;
      final type = _shipTypeLabel(typeRaw);
      final dest = (raw.length > 18 && raw[18] is String)
          ? (raw[18] as String).trim()
          : '';
      final eta = (raw.length > 19 && raw[19] is String)
          ? (raw[19] as String).trim()
          : '';

      out.add(
        ShipEntity(
          mmsi: mmsi,
          name: name.isEmpty ? 'MMSI $mmsi' : name,
          type: type,
          longitude: lon,
          latitude: lat,
          speed: sog,
          heading: heading,
          destination: dest,
          eta: eta,
        ),
      );
    } else if (raw is Map<String, dynamic>) {
      // Fallback if API ever returns object list
      final lonRaw = raw['LONGITUDE'] ?? raw['longitude'];
      final latRaw = raw['LATITUDE'] ?? raw['latitude'];
      if (lonRaw is! num || latRaw is! num) continue;

      final lon = lonRaw.toDouble();
      final lat = latRaw.toDouble();
      if (lon < -180 || lon > 180 || lat < -90 || lat > 90) continue;

      final mmsi = (raw['MMSI'] ?? raw['mmsi'] ?? '').toString();
      final name = (raw['NAME'] ?? raw['name'] ?? 'MMSI $mmsi').toString().trim();
      final speed = ((raw['SOG'] ?? raw['speed']) as num?)?.toDouble() ?? 0.0;
      final heading = ((raw['HEADING'] ?? raw['heading'] ?? raw['COG']) as num?)
          ?.toDouble() ??
          0.0;

      out.add(
        ShipEntity(
          mmsi: mmsi,
          name: name,
          type: _shipTypeLabel(raw['TYPE'] ?? raw['type']),
          longitude: lon,
          latitude: lat,
          speed: speed,
          heading: heading,
          destination: (raw['DEST'] ?? raw['destination'] ?? '').toString(),
          eta: (raw['ETA'] ?? raw['eta'] ?? '').toString(),
        ),
      );
    }
  }

  return out;
}

String _shipTypeLabel(dynamic rawType) {
  final code = rawType is num ? rawType.toInt() : int.tryParse('$rawType') ?? 0;
  if (code >= 70 && code < 80) return 'Cargo';
  if (code >= 80 && code < 90) return 'Tanker';
  if (code >= 60 && code < 70) return 'Passenger';
  if (code >= 30 && code < 40) return 'Fishing';
  if (code == 52) return 'Tug';
  return 'Vessel';
}

/// Deterministic simulated fleet along major shipping chokepoints.
/// Used only when AISHUB_KEY is not configured.
List<ShipEntity> generateDemoFleet(int tick) {
  // Chokepoint corridors: (name, centerLat, centerLon, spreadLat, spreadLon, count, baseHeading)
  const corridors = [
    ('Strait of Malacca', 3.0, 100.5, 2.8, 4.5, 45, 120.0),
    ('Singapore Strait', 1.2, 103.8, 0.6, 0.8, 35, 115.0),
    ('Suez Canal', 30.5, 32.3, 2.2, 0.6, 28, 350.0),
    ('Strait of Hormuz', 26.2, 56.5, 1.2, 1.8, 30, 295.0),
    ('Strait of Gibraltar', 36.0, -5.6, 1.2, 1.5, 30, 265.0),
    ('English Channel', 50.2, 0.5, 1.8, 4.5, 35, 65.0),
    ('Panama Canal', 9.1, -79.7, 0.8, 1.0, 24, 320.0),
    ('Arabian Sea', 18.5, 66.0, 4.0, 5.0, 30, 250.0),
    ('East China Sea', 29.5, 124.5, 3.0, 4.0, 32, 45.0),
    ('South China Sea', 14.0, 114.0, 4.0, 4.0, 28, 210.0),
  ];

  final rng = math.Random(0xA15);
  final out = <ShipEntity>[];

  for (final c in corridors) {
    for (var i = 0; i < c.$6; i++) {
      final baseLat = c.$2 + (rng.nextDouble() - 0.5) * 2 * c.$3;
      final baseLon = c.$3 + (rng.nextDouble() - 0.5) * 2 * c.$4;
      final speed = 8.0 + rng.nextDouble() * 14.0; // knots
      final heading = (c.$7 + (rng.nextDouble() - 0.5) * 40.0) % 360.0;

      // Advance position slightly per tick using approximate nautical degrees
      final hours = tick * (30.0 / 3600.0);
      final dLat = math.cos(heading * math.pi / 180.0) * speed * hours / 60.0;
      final dLon = math.sin(heading * math.pi / 180.0) * speed * hours / 60.0;

      final type = _pickType(i % 7);
      out.add(
        ShipEntity(
          mmsi: '${200000000 + c.$1.hashCode.abs() % 800000 + i}',
          name: 'DEMO ${c.$1.split(' ').last.toUpperCase()} $i',
          type: type,
          longitude: baseLon + dLon,
          latitude: (baseLat + dLat).clamp(-85.0, 85.0),
          speed: speed,
          heading: heading,
          destination: c.$1,
          eta: '12:00 UTC',
        ),
      );
    }
  }
  return out;
}

String _pickType(int i) {
  const types = ['Cargo', 'Tanker', 'Cargo', 'Tanker', 'Passenger', 'Tug', 'Fishing'];
  return types[i % types.length];
}
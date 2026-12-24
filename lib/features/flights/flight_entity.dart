import 'dart:convert';

/// Plain Dart model for one OpenSky state vector.
/// Primitive fields only so it can be returned across isolates cleanly.
class FlightEntity {
  final String icao24;
  final String callsign;
  final String country;
  final double longitude;
  final double latitude;
  final double? altitude;
  final double? velocity;
  final double? trueTrack;
  final double? verticalRate;
  final String? squawk;
  final bool onGround;

  const FlightEntity({
    required this.icao24,
    required this.callsign,
    required this.country,
    required this.longitude,
    required this.latitude,
    this.altitude,
    this.velocity,
    this.trueTrack,
    this.verticalRate,
    this.squawk,
    this.onGround = false,
  });
}

/// Top-level parser so it can be run in a background isolate via Isolate.run.
List<FlightEntity> parseOpenSkyResponse(String body) {
  final decoded = jsonDecode(body);
  if (decoded is! Map<String, dynamic>) return const [];

  final states = decoded['states'];
  if (states is! List) return const [];

  final out = <FlightEntity>[];

  for (final raw in states) {
    if (raw is! List || raw.length < 15) continue;

    final lonRaw = raw[5];
    final latRaw = raw[6];
    if (lonRaw is! num || latRaw is! num) continue;

    final lon = lonRaw.toDouble();
    final lat = latRaw.toDouble();
    if (lon < -180 || lon > 180 || lat < -90 || lat > 90) continue;

    final icao = (raw[0] as String?) ?? '';
    if (icao.isEmpty) continue;

    final callsign = ((raw[1] as String?) ?? '').trim();
    final country = (raw[2] as String?) ?? '';

    final baroAlt = raw[7];
    final geoAlt = raw[13];
    final altitude = (baroAlt is num)
        ? baroAlt.toDouble()
        : (geoAlt is num ? geoAlt.toDouble() : null);

    final onGround = (raw[8] as bool?) ?? false;

    final velocityRaw = raw[9];
    final trackRaw = raw[10];
    final vertRateRaw = raw[11];

    out.add(
      FlightEntity(
        icao24: icao,
        callsign: callsign,
        country: country,
        longitude: lon,
        latitude: lat,
        altitude: altitude,
        velocity: velocityRaw is num ? velocityRaw.toDouble() : null,
        trueTrack: trackRaw is num ? trackRaw.toDouble() : null,
        verticalRate: vertRateRaw is num ? vertRateRaw.toDouble() : null,
        squawk: raw[14] as String?,
        onGround: onGround,
      ),
    );
  }

  return out;
}
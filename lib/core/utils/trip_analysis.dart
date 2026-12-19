import 'dart:math' as math;

import 'package:traccar_manager/core/models/position.dart';

class TripStop {
  const TripStop({
    required this.start,
    required this.end,
    required this.latitude,
    required this.longitude,
    this.address,
  });

  final DateTime start;
  final DateTime end;
  final double latitude;
  final double longitude;
  final String? address;

  Duration get duration => end.difference(start);
}

class TripAnalysis {
  const TripAnalysis({
    required this.distanceKm,
    required this.duration,
    required this.stoppedDuration,
    required this.maxSpeedKmh,
    required this.avgSpeedKmh,
    required this.stops,
    this.startTime,
    this.endTime,
  });

  final double distanceKm;
  final Duration duration;
  final Duration stoppedDuration;
  final double maxSpeedKmh;
  final double avgSpeedKmh;
  final List<TripStop> stops;
  final DateTime? startTime;
  final DateTime? endTime;

  Duration get movingDuration {
    final value = duration - stoppedDuration;
    return value.isNegative ? Duration.zero : value;
  }

  static const empty = TripAnalysis(
    distanceKm: 0,
    duration: Duration.zero,
    stoppedDuration: Duration.zero,
    maxSpeedKmh: 0,
    avgSpeedKmh: 0,
    stops: [],
  );
}

double haversineKm(double lat1, double lon1, double lat2, double lon2) {
  const earthRadiusKm = 6371.0088;
  final dLat = _toRadians(lat2 - lat1);
  final dLon = _toRadians(lon2 - lon1);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_toRadians(lat1)) *
          math.cos(_toRadians(lat2)) *
          math.sin(dLon / 2) *
          math.sin(dLon / 2);
  return earthRadiusKm * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

double _toRadians(double degrees) => degrees * math.pi / 180;

TripAnalysis analyzeTrip(List<Position> input) {
  final positions = List<Position>.from(input)
    ..sort((a, b) => a.fixTime.compareTo(b.fixTime));

  if (positions.length < 2) {
    return TripAnalysis(
      distanceKm: 0,
      duration: Duration.zero,
      stoppedDuration: Duration.zero,
      maxSpeedKmh: positions.isEmpty ? 0 : positions.first.speedKmh,
      avgSpeedKmh: 0,
      stops: const [],
      startTime: positions.isEmpty ? null : positions.first.fixTime,
      endTime: positions.isEmpty ? null : positions.first.fixTime,
    );
  }

  var distanceKm = 0.0;
  var maxSpeed = 0.0;
  for (var i = 0; i < positions.length; i++) {
    final current = positions[i];
    if (current.speedKmh > maxSpeed) maxSpeed = current.speedKmh;
    if (i == 0) continue;

    final previous = positions[i - 1];
    final segmentKm = haversineKm(
      previous.latitude,
      previous.longitude,
      current.latitude,
      current.longitude,
    );

    // Ignora saltos absurdos de GPS (ex.: coordenada 0,0 ou perda de fix).
    final seconds = current.fixTime.difference(previous.fixTime).inSeconds;
    final maxReasonableKm = seconds > 0 ? (seconds * 90 / 3600) : 0.4;
    if (segmentKm <= math.max(1.5, maxReasonableKm)) {
      distanceKm += segmentKm;
    }
  }

  final startTime = positions.first.fixTime;
  final endTime = positions.last.fixTime;
  final duration = endTime.difference(startTime);

  final stops = <TripStop>[];
  TripStop? openStop;
  for (final position in positions) {
    final isStopped = position.speedKmh <= 2.5;
    if (isStopped) {
      if (openStop == null) {
        openStop = TripStop(
          start: position.fixTime,
          end: position.fixTime,
          latitude: position.latitude,
          longitude: position.longitude,
          address: _nonEmpty(position.address),
        );
      } else {
        openStop = TripStop(
          start: openStop.start,
          end: position.fixTime,
          latitude: openStop.latitude,
          longitude: openStop.longitude,
          address: openStop.address ?? _nonEmpty(position.address),
        );
      }
    } else if (openStop != null) {
      if (openStop.duration.inMinutes >= 2) {
        stops.add(openStop);
      }
      openStop = null;
    }
  }
  if (openStop != null && openStop.duration.inMinutes >= 2) {
    stops.add(openStop);
  }

  var stoppedDuration = Duration.zero;
  for (final stop in stops) {
    stoppedDuration += stop.duration;
  }
  if (stoppedDuration > duration) {
    stoppedDuration = duration;
  }
  final movingDuration = duration - stoppedDuration;
  final movingHours = movingDuration.inSeconds / 3600;
  final avgSpeed = movingHours > 0 ? distanceKm / movingHours : 0.0;

  return TripAnalysis(
    distanceKm: distanceKm,
    duration: duration,
    stoppedDuration: stoppedDuration,
    maxSpeedKmh: maxSpeed,
    avgSpeedKmh: avgSpeed,
    stops: stops,
    startTime: startTime,
    endTime: endTime,
  );
}

String? _nonEmpty(String? value) {
  if (value == null) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

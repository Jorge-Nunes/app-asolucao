import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

class MapFit {
  const MapFit({required this.center, required this.zoom});

  final LatLng center;
  final double zoom;
}

/// Calcula centro e zoom sem depender do tamanho momentâneo do widget.
///
/// O [CameraFit.coordinates] do flutter_map pode receber um viewport ainda
/// sem layout no `onMapReady`, gerando zoom 3 e centro incorreto. Este cálculo
/// usa apenas a dispersão geográfica dos pontos.
MapFit fitCoordinates(
  List<LatLng> points, {
  double minZoom = 4,
  double maxZoom = 15.5,
  double paddingFactor = 1.15,
}) {
  if (points.isEmpty) {
    return const MapFit(center: LatLng(-23.550520, -46.633308), zoom: 12.5);
  }
  if (points.length == 1) {
    return MapFit(center: points.first, zoom: maxZoom);
  }

  var minLat = points.first.latitude;
  var maxLat = points.first.latitude;
  var minLon = points.first.longitude;
  var maxLon = points.first.longitude;
  for (final point in points) {
    minLat = math.min(minLat, point.latitude);
    maxLat = math.max(maxLat, point.latitude);
    minLon = math.min(minLon, point.longitude);
    maxLon = math.max(maxLon, point.longitude);
  }

  final center = LatLng((minLat + maxLat) / 2, (minLon + maxLon) / 2);
  final latSpan = math.max(maxLat - minLat, 0.0015);
  final lonSpan = math.max(maxLon - minLon, 0.0015);
  final span = math.max(latSpan, lonSpan) * paddingFactor;
  final zoom = (math.log(180 / span) / math.ln2).clamp(minZoom, maxZoom);
  return MapFit(center: center, zoom: zoom.toDouble());
}

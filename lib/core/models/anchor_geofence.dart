import 'package:latlong2/latlong.dart';

/// Cerca âncora criada pelo app (geofence circular no Traccar).
class AnchorGeofence {
  const AnchorGeofence({
    required this.id,
    required this.deviceId,
    required this.name,
    required this.center,
    required this.radiusMeters,
    required this.area,
  });

  /// Marcador próprio do app. A Tarkan usa `isAnchor` para esconder cercas da
  /// lista de Geocercas e mostrá-las como "âncora"; não queremos esse efeito.
  static const String appDescription = 'Cerca âncora criada pelo app A Solução';

  final int id;
  final int deviceId;
  final String name;
  final LatLng center;
  final double radiusMeters;
  final String area;

  static final RegExp _circlePattern = RegExp(
    r'CIRCLE\s*\(\s*(-?\d+(?:\.\d+)?)\s+(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*\)',
    caseSensitive: false,
  );

  static AnchorGeofence? fromJson(Map<String, dynamic> json) {
    final attributes = json['attributes'];
    if (attributes is! Map) return null;
    final markedByApp = attributes['appAnchor'] == true;
    final legacyAnchor = attributes['isAnchor'] == true;
    if (!markedByApp && !legacyAnchor) return null;
    final rawDeviceId = attributes['deviceId'];
    if (rawDeviceId is! num) return null;
    final deviceId = rawDeviceId.toInt();
    final area = json['area']?.toString() ?? '';
    final match = _circlePattern.firstMatch(area);
    if (match == null) return null;
    final latitude = double.tryParse(match.group(1)!);
    final longitude = double.tryParse(match.group(2)!);
    final radius = double.tryParse(match.group(3)!);
    final id = json['id'];
    if (latitude == null ||
        longitude == null ||
        radius == null ||
        id is! int ||
        radius <= 0) {
      return null;
    }
    return AnchorGeofence(
      id: id,
      deviceId: deviceId,
      name: json['name']?.toString() ?? 'Cerca âncora',
      center: LatLng(latitude, longitude),
      radiusMeters: radius,
      area: area,
    );
  }

  /// Âncora criada por versões antigas do app, que usavam `isAnchor` e por isso
  /// ficava oculta na tela de Geocercas do Tarkan.
  static bool isLegacy(Map<String, dynamic> json) {
    final attributes = json['attributes'];
    if (attributes is! Map || attributes['isAnchor'] != true) return false;
    if (attributes['appAnchor'] == true) return false;
    final description = json['description']?.toString() ?? '';
    final name = json['name']?.toString() ?? '';
    return description == appDescription || name.startsWith('Cerca •');
  }

  /// Payload para transformar uma âncora legada em geofence normal.
  static Map<String, dynamic> visiblePayload(Map<String, dynamic> json) {
    final attributes = Map<String, dynamic>.from(
      json['attributes'] is Map ? json['attributes'] as Map : const {},
    )..remove('isAnchor');
    attributes['appAnchor'] = true;
    return {...json, 'attributes': attributes};
  }

  /// Fallback para respostas de criação que não tragam `area`.
  factory AnchorGeofence.fromCreated({
    required int id,
    required int deviceId,
    required String name,
    required LatLng center,
    required double radiusMeters,
  }) {
    return AnchorGeofence(
      id: id,
      deviceId: deviceId,
      name: name,
      center: center,
      radiusMeters: radiusMeters,
      area: 'CIRCLE (${center.latitude} ${center.longitude}, $radiusMeters)',
    );
  }
}

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show MapType;
import 'package:traccar_manager/config/app_config.dart';

/// Estilos de mapa compartilhados entre o mapa ao vivo (Google Maps) e o
/// replay de trajetos (flutter_map/Esri).
enum FleetMapStyle { dark, light, satellite, hybrid, terrain }

extension FleetMapStyleX on FleetMapStyle {
  String get label => switch (this) {
    FleetMapStyle.dark => 'Escuro',
    FleetMapStyle.light => 'Claro',
    FleetMapStyle.satellite => 'Satélite',
    FleetMapStyle.hybrid => 'Híbrido',
    FleetMapStyle.terrain => 'Relevo',
  };

  String get subtitle => switch (this) {
    FleetMapStyle.dark => 'Grafite premium para operação noturna',
    FleetMapStyle.light => 'Ruas e rótulos com fundo claro',
    FleetMapStyle.satellite => 'Imagem aérea sem rótulos',
    FleetMapStyle.hybrid => 'Imagem aérea com ruas e lugares',
    FleetMapStyle.terrain => 'Curvas de nível e topografia',
  };

  IconData get icon => switch (this) {
    FleetMapStyle.dark => Icons.dark_mode_outlined,
    FleetMapStyle.light => Icons.light_mode_outlined,
    FleetMapStyle.satellite => Icons.satellite_alt_outlined,
    FleetMapStyle.hybrid => Icons.layers_outlined,
    FleetMapStyle.terrain => Icons.terrain_outlined,
  };

  MapType get googleMapType => switch (this) {
    FleetMapStyle.dark || FleetMapStyle.light => MapType.normal,
    FleetMapStyle.satellite => MapType.satellite,
    FleetMapStyle.hybrid => MapType.hybrid,
    FleetMapStyle.terrain => MapType.terrain,
  };

  String? get googleStyleJson =>
      this == FleetMapStyle.dark ? googleDarkMapStyle : null;

  /// Mapa base usado pelo flutter_map no replay de trajetos.
  String get tileUrl => switch (this) {
    FleetMapStyle.dark => AppConfig.mapDarkTileUrl,
    FleetMapStyle.light => AppConfig.mapLightTileUrl,
    FleetMapStyle.satellite ||
    FleetMapStyle.hybrid => AppConfig.mapSatelliteTileUrl,
    FleetMapStyle.terrain => _esriTerrainTileUrl,
  };

  /// Camada de rótulos/vias desenhada sobre o mapa base.
  String? get overlayTileUrl => switch (this) {
    FleetMapStyle.dark => AppConfig.mapDarkOverlayUrl,
    FleetMapStyle.light => AppConfig.mapLightOverlayUrl,
    FleetMapStyle.satellite => null,
    FleetMapStyle.hybrid => AppConfig.mapSatelliteOverlayUrl,
    FleetMapStyle.terrain => null,
  };

  String get attribution => switch (this) {
    FleetMapStyle.satellite ||
    FleetMapStyle.hybrid => AppConfig.mapSatelliteAttribution,
    _ => AppConfig.mapAttribution,
  };

  Color get mapBackgroundColor => switch (this) {
    FleetMapStyle.dark => const Color(0xFF0F0E0B),
    FleetMapStyle.light => const Color(0xFFE9E6DE),
    FleetMapStyle.satellite || FleetMapStyle.hybrid => AppConfig.darkBackground,
    FleetMapStyle.terrain => const Color(0xFFE7E1D4),
  };

  bool get usesLightBase =>
      this == FleetMapStyle.light || this == FleetMapStyle.terrain;
}

const _esriTerrainTileUrl =
    'https://server.arcgisonline.com/ArcGIS/rest/services/World_Topo_Map/'
    'MapServer/tile/{z}/{y}/{x}';

const googleDarkMapStyle = '''
[
  {"elementType": "geometry", "stylers": [{"color": "#14130f"}]},
  {"elementType": "labels.icon", "stylers": [{"visibility": "off"}]},
  {"elementType": "labels.text.fill", "stylers": [{"color": "#928c7d"}]},
  {"elementType": "labels.text.stroke", "stylers": [{"color": "#0a0a08"}]},
  {"featureType": "administrative", "elementType": "geometry.stroke", "stylers": [{"color": "#2a2822"}]},
  {"featureType": "administrative.land_parcel", "stylers": [{"visibility": "off"}]},
  {"featureType": "landscape.natural", "elementType": "geometry", "stylers": [{"color": "#18170f"}]},
  {"featureType": "poi", "elementType": "geometry", "stylers": [{"color": "#1b1913"}]},
  {"featureType": "poi", "elementType": "labels.text.fill", "stylers": [{"color": "#7f7a6c"}]},
  {"featureType": "poi.park", "elementType": "geometry", "stylers": [{"color": "#161c13"}]},
  {"featureType": "road", "elementType": "geometry", "stylers": [{"color": "#26231b"}]},
  {"featureType": "road", "elementType": "geometry.stroke", "stylers": [{"color": "#12110e"}]},
  {"featureType": "road.arterial", "elementType": "geometry", "stylers": [{"color": "#2c281e"}]},
  {"featureType": "road.highway", "elementType": "geometry", "stylers": [{"color": "#3a3120"}]},
  {"featureType": "road.highway", "elementType": "geometry.stroke", "stylers": [{"color": "#1a1812"}]},
  {"featureType": "road", "elementType": "labels.text.fill", "stylers": [{"color": "#a09a8b"}]},
  {"featureType": "transit", "elementType": "geometry", "stylers": [{"color": "#1d1b14"}]},
  {"featureType": "water", "elementType": "geometry", "stylers": [{"color": "#0b1013"}]},
  {"featureType": "water", "elementType": "labels.text.fill", "stylers": [{"color": "#4e6870"}]}
]
''';

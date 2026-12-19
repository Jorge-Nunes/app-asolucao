import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:traccar_manager/core/models/anchor_geofence.dart';

void main() {
  group('AnchorGeofence', () {
    test('lê uma cerca circular do Traccar', () {
      final anchor = AnchorGeofence.fromJson({
        'id': 42,
        'name': 'Cerca • Hilux',
        'area': 'CIRCLE (-23.561414 -46.655881, 300.0)',
        'attributes': {'deviceId': 7, 'appAnchor': true},
      });

      expect(anchor, isNotNull);
      expect(anchor!.id, 42);
      expect(anchor.deviceId, 7);
      expect(anchor.center.latitude, closeTo(-23.561414, 0.000001));
      expect(anchor.center.longitude, closeTo(-46.655881, 0.000001));
      expect(anchor.radiusMeters, 300);
    });

    test('mantém compatibilidade com âncoras antigas', () {
      final anchor = AnchorGeofence.fromJson({
        'id': 43,
        'name': 'Cerca • Hilux',
        'area': 'CIRCLE (-23.561414 -46.655881, 300.0)',
        'attributes': {'deviceId': 7, 'isAnchor': true},
      });

      expect(anchor, isNotNull);
      expect(anchor!.id, 43);
    });

    test('detecta e converte âncoras antigas para geofence normal', () {
      final legacy = {
        'id': 44,
        'name': 'Cerca • Hilux',
        'description': AnchorGeofence.appDescription,
        'area': 'CIRCLE (-23.561414 -46.655881, 300.0)',
        'attributes': {'deviceId': 7, 'isAnchor': true},
      };

      expect(AnchorGeofence.isLegacy(legacy), isTrue);
      final payload = AnchorGeofence.visiblePayload(legacy);
      expect((payload['attributes'] as Map).containsKey('isAnchor'), isFalse);
      expect((payload['attributes'] as Map)['appAnchor'], isTrue);

      final anchor = AnchorGeofence.fromJson(payload);
      expect(anchor?.id, 44);
    });

    test('não converte âncora nativa da Tarkan', () {
      final native = {
        'id': 45,
        'name': 'Ancora Hilux',
        'description': '',
        'area': 'CIRCLE (-23.561414 -46.655881, 150)',
        'attributes': {'deviceId': 7, 'isAnchor': true},
      };

      expect(AnchorGeofence.isLegacy(native), isFalse);
    });

    test('ignora geofence que não é âncora', () {
      final anchor = AnchorGeofence.fromJson({
        'id': 1,
        'area': 'CIRCLE (-23.5 -46.6, 150)',
        'attributes': {'deviceId': 7, 'isAnchor': false},
      });
      expect(anchor, isNull);
    });

    test('ignora área que não é um círculo', () {
      final anchor = AnchorGeofence.fromJson({
        'id': 1,
        'area': 'POLYGON ((0 0, 1 0, 1 1, 0 0))',
        'attributes': {'deviceId': 7, 'isAnchor': true},
      });
      expect(anchor, isNull);
    });

    test('constrói fallback após criação sem área', () {
      final anchor = AnchorGeofence.fromCreated(
        id: 9,
        deviceId: 3,
        name: 'Cerca âncora',
        center: const LatLng(-23.5, -46.6),
        radiusMeters: 500,
      );
      expect(anchor.radiusMeters, 500);
      expect(anchor.area, contains('CIRCLE (-23.5 -46.6, 500.0)'));
    });
  });
}

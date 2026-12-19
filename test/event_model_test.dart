import 'package:flutter_test/flutter_test.dart';
import 'package:traccar_manager/core/models/event.dart';

void main() {
  group('Event', () {
    test('lê eventTime do endpoint de relatório', () {
      final event = Event.fromJson({
        'id': 42,
        'type': 'ignitionOn',
        'eventTime': '2026-11-26T01:48:39.000+00:00',
        'deviceId': 989,
        'positionId': 123,
        'attributes': {'ignition': true},
      });

      expect(event.id, 42);
      expect(event.type, 'ignitionOn');
      expect(event.deviceId, 989);
      expect(
        event.serverTime.toUtc(),
        DateTime.parse('2026-11-26T01:48:39.000Z'),
      );
    });

    test('continua lendo serverTime do endpoint legado', () {
      final event = Event.fromJson({
        'id': 7,
        'type': 'ignitionOff',
        'serverTime': '2026-11-26T10:56:38.000Z',
        'deviceId': 1,
      });

      expect(
        event.serverTime.toUtc(),
        DateTime.parse('2026-11-26T10:56:38.000Z'),
      );
    });
  });
}

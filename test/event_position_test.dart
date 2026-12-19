import 'package:flutter_test/flutter_test.dart';
import 'package:traccar_manager/core/models/event.dart';
import 'package:traccar_manager/core/models/position.dart';
import 'package:traccar_manager/core/utils/event_position.dart';

Position _position(int id, DateTime time) {
  return Position(
    id: id,
    deviceId: 1,
    serverTime: time,
    deviceTime: time,
    fixTime: time,
    latitude: -23.55,
    longitude: -46.63,
    speed: 0,
    course: 0,
  );
}

Event _event(DateTime time, {int? positionId}) {
  return Event(
    id: 1,
    type: 'ignitionOn',
    serverTime: time,
    deviceId: 1,
    positionId: positionId,
  );
}

void main() {
  group('closestPositionToEvent', () {
    test('prioriza o positionId informado no evento', () {
      final at = DateTime(2026, 11, 28, 14, 55);
      final route = [
        _position(10, at.subtract(const Duration(minutes: 1))),
        _position(11, at),
        _position(12, at.add(const Duration(minutes: 1))),
      ];

      final result = closestPositionToEvent(_event(at, positionId: 11), route);

      expect(result?.id, 11);
    });

    test('usa a posição mais próxima do horário do evento', () {
      final at = DateTime(2026, 11, 28, 14, 55);
      final route = [
        _position(20, at.subtract(const Duration(minutes: 5))),
        _position(21, at.add(const Duration(minutes: 2))),
        _position(22, at.add(const Duration(minutes: 10))),
      ];

      final result = closestPositionToEvent(_event(at), route);

      expect(result?.id, 21);
    });

    test('devolve nulo quando não há histórico', () {
      final result = closestPositionToEvent(
        _event(DateTime(2026, 11, 28, 14, 55)),
        const [],
      );

      expect(result, isNull);
    });
  });
}

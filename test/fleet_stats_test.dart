import 'package:flutter_test/flutter_test.dart';
import 'package:traccar_manager/core/models/device.dart';
import 'package:traccar_manager/core/models/position.dart';
import 'package:traccar_manager/core/utils/fleet_stats.dart';

Device _device(int id, {required String status}) {
  return Device(
    id: id,
    name: 'Veículo $id',
    uniqueId: 'UID$id',
    status: status,
  );
}

Position _position(int deviceId, {required bool moving}) {
  final time = DateTime.utc(2026, 1, 1, 12);
  return Position(
    id: deviceId,
    deviceId: deviceId,
    serverTime: time,
    deviceTime: time,
    fixTime: time,
    latitude: -20,
    longitude: -47,
    speed: moving ? 10 : 0,
    course: 0,
  );
}

void main() {
  group('FleetStats', () {
    test('fecha total, online, offline, movimento e parados', () {
      final devices = [
        _device(1, status: 'online'),
        _device(2, status: 'online'),
        _device(3, status: 'online'),
        _device(4, status: 'offline'),
      ];
      final positions = {
        1: _position(1, moving: true),
        2: _position(2, moving: false),
        4: _position(4, moving: true), // posição antiga não conta como online
      };

      final stats = FleetStats.from(devices: devices, positions: positions);

      expect(stats.total, 4);
      expect(stats.online, 3);
      expect(stats.offline, 1);
      expect(stats.moving, 1);
      expect(stats.stopped, 2);
      expect(stats.total, stats.online + stats.offline);
      expect(stats.online, stats.moving + stats.stopped);
      expect(stats.onlineRatio, 0.75);
    });

    test('veículo online sem posição conta como parado', () {
      final stats = FleetStats.from(
        devices: [_device(1, status: 'online')],
        positions: const {},
      );

      expect(stats.online, 1);
      expect(stats.moving, 0);
      expect(stats.stopped, 1);
    });

    test('offline nunca conta como em movimento ou parado', () {
      final device = _device(1, status: 'offline');
      final position = _position(1, moving: true);

      expect(FleetStats.isMoving(device, position), isFalse);
      expect(FleetStats.isStopped(device, position), isFalse);
    });

    test('frota vazia não divide por zero', () {
      final stats = FleetStats.from(devices: const [], positions: const {});

      expect(stats.total, 0);
      expect(stats.onlineRatio, 0);
    });
  });
}

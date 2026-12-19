import '../models/device.dart';
import '../models/position.dart';

/// Regras únicas de status da frota.
///
/// "Online" vem do status do dispositivo; "em movimento" e "parado" são
/// subconjuntos de online. Assim os números sempre fecham:
///
///   total = online + offline
///   online = em movimento + parados
class FleetStats {
  const FleetStats({
    required this.total,
    required this.online,
    required this.offline,
    required this.moving,
    required this.stopped,
  });

  final int total;
  final int online;
  final int offline;
  final int moving;
  final int stopped;

  static bool isOnline(Device device) => device.status == 'online';

  static bool isMoving(Device device, Position? position) =>
      isOnline(device) && (position?.isMoving ?? false);

  /// Online e sem movimento. Um veículo online sem posição conta como parado,
  /// para que online = em movimento + parados.
  static bool isStopped(Device device, Position? position) =>
      isOnline(device) && !(position?.isMoving ?? false);

  double get onlineRatio => total == 0 ? 0 : online / total;

  factory FleetStats.from({
    required List<Device> devices,
    required Map<int, Position> positions,
  }) {
    var online = 0;
    var moving = 0;
    for (final device in devices) {
      if (!isOnline(device)) continue;
      online++;
      if (isMoving(device, positions[device.id])) moving++;
    }
    return FleetStats(
      total: devices.length,
      online: online,
      offline: devices.length - online,
      moving: moving,
      stopped: online - moving,
    );
  }
}

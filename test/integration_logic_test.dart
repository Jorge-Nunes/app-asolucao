import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:traccar_manager/core/models/device.dart';
import 'package:traccar_manager/core/models/position.dart';
import 'package:traccar_manager/core/utils/map_fit.dart';
import 'package:traccar_manager/core/utils/trip_analysis.dart';
import 'package:traccar_manager/core/widgets/app_ui.dart';

Position _position({
  required int id,
  required DateTime time,
  required double lat,
  required double lon,
  required double kmh,
  String? address,
}) {
  return Position(
    id: id,
    deviceId: 1,
    serverTime: time,
    deviceTime: time,
    fixTime: time,
    latitude: lat,
    longitude: lon,
    speed: kmh / 1.852,
    course: 0,
    address: address,
    attributes: {'ignition': kmh > 0},
  );
}

void main() {
  group('placa e bateria', () {
    test('usa attributes.placa antes do uniqueId', () {
      final device = Device.fromJson({
        'id': 989,
        'name': 'Testes',
        'uniqueId': '865893088213592',
        'status': 'online',
        'attributes': {'placa': 'ebr9047'},
      });
      expect(device.plate, 'EBR9047');
      expect(device.plateOrFallback, 'EBR9047');
    });

    test('usa o nome quando ele tem formato de placa', () {
      final device = Device.fromJson({
        'id': 525,
        'name': 'BAM-0E49',
        'uniqueId': '869731053548616',
        'status': 'offline',
      });
      expect(device.plate, 'BAM0E49');
    });

    test('não confunde percentual de bateria com tensão', () {
      final position = Position(
        id: 1,
        deviceId: 989,
        serverTime: DateTime(2026, 11, 25),
        deviceTime: DateTime(2026, 11, 25),
        fixTime: DateTime(2026, 11, 25),
        latitude: -23.44,
        longitude: -46.72,
        speed: 0,
        course: 0,
        attributes: {'batteryLevel': 83},
      );
      expect(position.batteryVoltage, isNull);
      expect(position.batteryDisplay, '83%');
    });

    test('prioriza percentual quando tensão e percentual chegam juntos', () {
      final position = Position(
        id: 1,
        deviceId: 989,
        serverTime: DateTime(2026, 11, 25),
        deviceTime: DateTime(2026, 11, 25),
        fixTime: DateTime(2026, 11, 25),
        latitude: -23.44,
        longitude: -46.72,
        speed: 0,
        course: 0,
        attributes: {'battery': 12.4, 'batteryLevel': 16},
      );
      expect(position.batteryVoltage, 12.4);
      expect(position.batteryLevelPercent, 16);
      expect(position.batteryDisplay, '16%');
    });

    test('usa tensão quando o rastreador não informa percentual', () {
      final position = Position(
        id: 1,
        deviceId: 989,
        serverTime: DateTime(2026, 11, 25),
        deviceTime: DateTime(2026, 11, 25),
        fixTime: DateTime(2026, 11, 25),
        latitude: -23.44,
        longitude: -46.72,
        speed: 0,
        course: 0,
        attributes: {'battery': 12.4},
      );
      expect(position.batteryLevelPercent, isNull);
      expect(position.batteryDisplay, '12.4 V');
    });
  });

  group('ícone do veículo', () {
    Device deviceWithCategory(String name, String category, {String? model}) {
      return Device.fromJson({
        'id': 1,
        'name': name,
        'uniqueId': '869731053548616',
        'status': 'online',
        'category': category,
        if (model != null) 'model': model,
      });
    }

    test('usa a categoria quando não há modelo específico', () {
      expect(
        vehicleAssetFor(deviceWithCategory('Opalao 6 Caneco', 'motorcycle')),
        'assets/vehicles/motorcycle.webp',
      );
      expect(
        vehicleAssetFor(deviceWithCategory('Caminhão 01', 'truck')),
        'assets/vehicles/Truck.webp',
      );
      expect(
        vehicleAssetFor(deviceWithCategory('Van da equipe', 'van')),
        'assets/vehicles/van.webp',
      );
      expect(
        vehicleAssetFor(deviceWithCategory('Ônibus escolar', 'bus')),
        'assets/vehicles/Bus.webp',
      );
    });

    test('modelo específico continua tendo prioridade', () {
      expect(
        vehicleAssetFor(
          deviceWithCategory('Moto da loja', 'motorcycle', model: 'PCX 160'),
        ),
        'assets/vehicles/PcxWhite.webp',
      );
    });

    test('carro comum continua usando o asset de carro', () {
      expect(
        vehicleAssetFor(deviceWithCategory('Sedan', 'car')),
        'assets/vehicles/car.webp',
      );
    });
  });

  group('fitCoordinates', () {
    test('calcula centro e zoom de pontos de São Paulo', () {
      final fit = fitCoordinates(const [
        LatLng(-23.56, -46.65),
        LatLng(-23.55, -46.63),
        LatLng(-23.57, -46.67),
      ]);
      expect(fit.center.latitude, closeTo(-23.56, 0.001));
      expect(fit.center.longitude, closeTo(-46.65, 0.001));
      expect(fit.zoom, greaterThan(10));
      expect(fit.zoom, lessThanOrEqualTo(15.5));
    });

    test('usa zoom de detalhe para um único ponto', () {
      final fit = fitCoordinates(const [LatLng(-23.55, -46.63)]);
      expect(fit.center, const LatLng(-23.55, -46.63));
      expect(fit.zoom, 15.5);
    });
  });

  group('analyzeTrip', () {
    test('soma distância, duração e detecta paradas', () {
      final start = DateTime(2026, 11, 25, 8);
      final positions = <Position>[
        _position(
          id: 1,
          time: start,
          lat: -23.5600,
          lon: -46.6500,
          kmh: 0,
          address: 'Base',
        ),
        _position(
          id: 2,
          time: start.add(const Duration(minutes: 5)),
          lat: -23.5600,
          lon: -46.6500,
          kmh: 0,
          address: 'Base',
        ),
        _position(
          id: 3,
          time: start.add(const Duration(minutes: 10)),
          lat: -23.5600,
          lon: -46.6500,
          kmh: 0,
          address: 'Base',
        ),
        _position(
          id: 4,
          time: start.add(const Duration(minutes: 30)),
          lat: -23.5500,
          lon: -46.6400,
          kmh: 40,
        ),
        _position(
          id: 5,
          time: start.add(const Duration(minutes: 50)),
          lat: -23.5400,
          lon: -46.6300,
          kmh: 60,
        ),
      ];

      final analysis = analyzeTrip(positions);
      expect(analysis.distanceKm, greaterThan(1));
      expect(analysis.duration, const Duration(minutes: 50));
      expect(analysis.maxSpeedKmh, closeTo(60, 0.1));
      expect(analysis.stops, isNotEmpty);
      expect(analysis.stops.first.duration.inMinutes, greaterThanOrEqualTo(2));
      expect(analysis.startTime, start);
    });

    test('rota vazia não quebra', () {
      final analysis = analyzeTrip(const []);
      expect(analysis.distanceKm, 0);
      expect(analysis.duration, Duration.zero);
      expect(analysis.stops, isEmpty);
    });
  });
}

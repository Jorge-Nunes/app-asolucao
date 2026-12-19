import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:traccar_manager/core/models/device.dart';
import 'package:traccar_manager/features/map/vehicle_marker_icon.dart';

Device _device() {
  return Device(
    id: 1,
    name: 'Opalao 6 Caneco',
    uniqueId: 'EBR9047',
    status: 'online',
    category: 'motorcycle',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('desenha o pin selecionado com etiqueta', () async {
    final render = await renderVehicleMarker(
      device: _device(),
      color: const Color(0xFFF5EA03),
      background: const Color(0xFF191814),
      selected: true,
      moving: true,
      course: 45,
      label: 'Opalao 6 Caneco',
    );

    expect(render.bytes, isNotEmpty);
    expect(render.logicalWidth, greaterThan(84));
    expect(render.logicalHeight, greaterThan(84));
  });

  test('mantém o pin quadrado quando não há etiqueta', () async {
    final render = await renderVehicleMarker(
      device: _device(),
      color: const Color(0xFFF5EA03),
      background: const Color(0xFF191814),
      selected: false,
      moving: false,
      course: 0,
    );

    expect(render.bytes, isNotEmpty);
    expect(render.logicalWidth, closeTo(58, 0.01));
    expect(render.logicalHeight, closeTo(58, 0.01));
  });
}

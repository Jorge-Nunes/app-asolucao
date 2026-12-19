import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:traccar_manager/core/models/device.dart';
import 'package:traccar_manager/core/models/position.dart';
import 'package:traccar_manager/core/theme/app_theme.dart';
import 'package:traccar_manager/features/map/vehicle_card.dart';

Device _device({String status = 'offline'}) {
  return Device(
    id: 1,
    name: 'Opalao 6 Caneco',
    uniqueId: 'EBR9047',
    status: status,
    category: 'motorcycle',
  );
}

Position _position({bool moving = false, int battery = 16}) {
  final time = DateTime.now().subtract(const Duration(days: 3));
  return Position(
    id: 1,
    deviceId: 1,
    serverTime: time,
    deviceTime: time,
    fixTime: time,
    latitude: -23.5,
    longitude: -46.6,
    speed: moving ? 10 : 0,
    course: 45,
    address: 'R. Aurora do Norte, Jardim Líder - SP',
    attributes: {'ignition': moving, 'batteryLevel': battery},
  );
}

Widget _wrap({
  required Size size,
  required Widget child,
  double textScale = 1,
  Brightness brightness = Brightness.dark,
}) {
  return MaterialApp(
    theme:
        brightness == Brightness.light
            ? AppTheme.lightTheme
            : AppTheme.darkTheme,
    home: Builder(
      builder: (context) {
        return MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(size: size, textScaler: TextScaler.linear(textScale)),
          child: Scaffold(
            backgroundColor:
                brightness == Brightness.light
                    ? const Color(0xFFF4F0E6)
                    : Colors.black,
            body: Center(child: SizedBox(width: size.width - 24, child: child)),
          ),
        );
      },
    ),
  );
}

VehicleCard _card({
  required bool expanded,
  bool allowExpanded = true,
  String status = 'offline',
  bool moving = false,
  int battery = 16,
}) {
  return VehicleCard(
    device: _device(status: status),
    position: _position(moving: moving, battery: battery),
    expanded: expanded,
    allowExpanded: allowExpanded,
    followSelected: false,
    trailVisible: false,
    anchorRadius: null,
    onExpandedChanged: (_) {},
    onClose: () {},
    onFollow: () {},
    onTrail: () {},
    onReplay: () {},
    onAlerts: () {},
    onDetails: () {},
    onFocus: () {},
  );
}

void main() {
  testWidgets('card recolhido não estoura em 360x640 com fonte 1.3', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        size: const Size(360, 640),
        textScale: 1.3,
        child: _card(expanded: false),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.textContaining('Sem comunicação'), findsOneWidget);
    expect(find.text('16%'), findsOneWidget);
    expect(find.text('Ver detalhes'), findsOneWidget);
    expect(find.text('Trajeto'), findsNothing);
  });

  testWidgets('card expandido não estoura em 360x640 com fonte 1.3', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        size: const Size(360, 640),
        textScale: 1.3,
        child: _card(expanded: true),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.textContaining('Sem comunicação'), findsOneWidget);
    expect(find.text('Trajeto'), findsOneWidget);
    expect(find.text('Alertas'), findsOneWidget);
    expect(find.textContaining('R. Aurora'), findsOneWidget);
  });

  testWidgets('card online não estoura em 360x640 com fonte 1.3', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        size: const Size(360, 640),
        textScale: 1.3,
        child: _card(
          expanded: true,
          status: 'online',
          moving: true,
          battery: 83,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Em movimento'), findsOneWidget);
    expect(find.text('83%'), findsOneWidget);
  });

  testWidgets('card compacto ignora o estado expandido', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        size: const Size(360, 640),
        textScale: 1.3,
        child: _card(expanded: true, allowExpanded: false),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Trajeto'), findsNothing);
    expect(find.text('Ver detalhes'), findsOneWidget);
  });

  testWidgets('card offline em 412x915 cabe acima dos controles', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        size: const Size(412, 915),
        child: _card(expanded: true, status: 'offline'),
      ),
    );
    await tester.pumpAndSettle();

    final height = tester.getSize(find.byType(VehicleCard)).height;
    expect(tester.takeException(), isNull);
    expect(height, lessThanOrEqualTo(425));
  });

  testWidgets('card em 412x915 e tema claro não estoura', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        size: const Size(412, 915),
        textScale: 1.3,
        brightness: Brightness.light,
        child: _card(
          expanded: true,
          status: 'online',
          moving: true,
          battery: 83,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('83%'), findsOneWidget);
    expect(find.text('Em movimento'), findsOneWidget);
  });

  testWidgets('card online expandido ocupa a largura em 390x844', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        size: const Size(390, 844),
        child: _card(
          expanded: true,
          status: 'online',
          moving: true,
          battery: 83,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('83%'), findsOneWidget);
    expect(find.text('Ver detalhes'), findsOneWidget);
  });
}

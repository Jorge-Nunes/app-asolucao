import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:traccar_manager/core/models/device.dart';
import 'package:traccar_manager/core/models/position.dart';
import 'package:traccar_manager/core/theme/app_theme.dart';
import 'package:traccar_manager/features/map/street_view_card.dart';

void main() {
  final device = Device(
    id: 7,
    name: 'Testes 3',
    uniqueId: 'EBR9047',
    status: 'online',
    category: 'car',
  );
  final position = Position(
    id: 1,
    deviceId: 7,
    serverTime: DateTime(2026, 11, 26, 19),
    deviceTime: DateTime(2026, 11, 26, 19),
    fixTime: DateTime(2026, 11, 26, 19),
    latitude: -23.44836,
    longitude: -46.72065,
    speed: 0,
    course: 0,
  );
  final imageBytes = Uint8List.fromList(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8'
      '/x8AAusB9Wl2l9sAAAAASUVORK5CYII=',
    ),
  );

  Widget buildCard({
    required StreetViewLookCallback onLook,
    required StreetViewLookCallback onLookEnd,
    required VoidCallback onReset,
  }) {
    return MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 390,
            child: StreetViewCard(
              device: device,
              position: position,
              imageBytes: imageBytes,
              pano: null,
              heading: 0,
              pitch: 0,
              fov: 80,
              loading: false,
              unavailable: false,
              error: null,
              onClose: () {},
              onLook: onLook,
              onLookEnd: onLookEnd,
              onResetLook: onReset,
              onRetry: () {},
              onDetails: () {},
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('arrastar a imagem altera o rumo e solicita atualização', (
    tester,
  ) async {
    final looks = <List<double>>[];
    final ends = <List<double>>[];
    await tester.pumpWidget(
      buildCard(
        onLook: (heading, pitch, fov) => looks.add([heading, pitch, fov]),
        onLookEnd: (heading, pitch, fov) => ends.add([heading, pitch, fov]),
        onReset: () {},
      ),
    );
    await tester.pumpAndSettle();

    final surface = find.byWidgetPredicate(
      (widget) => widget is GestureDetector && widget.onScaleUpdate != null,
    );
    expect(surface, findsOneWidget);

    final gesture = await tester.startGesture(tester.getCenter(surface));
    await gesture.moveBy(const Offset(-120, 0));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(looks, isNotEmpty);
    expect(looks.last[0], isNot(closeTo(0, 0.01)));
    expect(ends, isNotEmpty);
    expect(ends.last[0], closeTo(looks.last[0], 0.01));
  });

  testWidgets('pinça altera o campo de visão do Street View', (tester) async {
    final fovs = <double>[];
    await tester.pumpWidget(
      buildCard(
        onLook: (_, _, fov) => fovs.add(fov),
        onLookEnd: (_, _, _) {},
        onReset: () {},
      ),
    );
    await tester.pumpAndSettle();

    final surface = find.byWidgetPredicate(
      (widget) => widget is GestureDetector && widget.onScaleUpdate != null,
    );
    final center = tester.getCenter(surface);
    final first = await tester.startGesture(
      center - const Offset(40, 0),
      pointer: 1,
    );
    final second = await tester.startGesture(
      center + const Offset(40, 0),
      pointer: 2,
    );
    await first.moveBy(const Offset(-45, 0));
    await second.moveBy(const Offset(45, 0));
    await tester.pump();
    await first.up();
    await second.up();
    await tester.pump(const Duration(milliseconds: 400));

    expect(fovs, isNotEmpty);
    expect(fovs.last, lessThan(80));
  });

  testWidgets('tocar no rumo volta ao rumo do veículo', (tester) async {
    var resets = 0;
    await tester.pumpWidget(
      buildCard(
        onLook: (_, _, _) {},
        onLookEnd: (_, _, _) {},
        onReset: () => resets++,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byTooltip('Voltar ao rumo do veículo e ao zoom padrão'),
    );
    await tester.pump();

    expect(resets, 1);
  });
}

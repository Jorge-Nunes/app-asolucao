import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:traccar_manager/core/models/device.dart';
import 'package:traccar_manager/core/theme/app_type.dart';
import 'package:traccar_manager/core/widgets/app_ui.dart';

final Map<String, ui.Image> _vehicleImageCache = {};

/// Resultado do desenho do marcador, compartilhado entre Google Maps e
/// flutter_map (replay de trajetos).
class VehicleMarkerRender {
  const VehicleMarkerRender({
    required this.bytes,
    required this.logicalWidth,
    required this.logicalHeight,
  });

  final Uint8List bytes;
  final double logicalWidth;
  final double logicalHeight;
}

Future<ui.Image?> _loadVehicleImage(String asset) async {
  final cached = _vehicleImageCache[asset];
  if (cached != null) return cached;
  try {
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    codec.dispose();
    _vehicleImageCache[asset] = frame.image;
    return frame.image;
  } catch (_) {
    if (asset == 'assets/vehicles/car.webp') return null;
    return _loadVehicleImage('assets/vehicles/car.webp');
  }
}

/// Ícone desenhado em runtime para manter o pin premium do app no Google Maps.
///
/// O Google Maps não aceita widgets Flutter como marcador; desenhamos o mesmo
/// vocabulário visual (círculo grafite, aro de estado, veículo e rumo) em PNG,
/// usando o mesmo render do veículo que aparece no restante do app.
Future<VehicleMarkerRender> renderVehicleMarker({
  required Device device,
  required Color color,
  required Color background,
  required bool selected,
  required bool moving,
  required double course,
  String? label,
}) async {
  final vehicleImage = await _loadVehicleImage(vehicleAssetFor(device));
  const baseCanvas = 256.0;
  const labelArea = 96.0;
  final showLabel = selected && label != null && label.trim().isNotEmpty;
  var canvasWidth = baseCanvas;
  var canvasHeight = baseCanvas;
  var pillWidth = 0.0;
  TextPainter? labelPainter;
  if (showLabel) {
    final foreground =
        background.computeLuminance() > 0.5
            ? const Color(0xFF17150F)
            : Colors.white;
    labelPainter = TextPainter(
      text: TextSpan(
        text: label.trim(),
        style: TextStyle(
          fontFamily: AppType.sans,
          fontSize: 34,
          height: 1.1,
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
      ),
      maxLines: 1,
      ellipsis: '…',
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 250);
    pillWidth = (labelPainter.width + 40).clamp(104.0, 286.0).toDouble();
    canvasWidth = math.max(baseCanvas, pillWidth + 20);
    canvasHeight = baseCanvas + labelArea;
  }
  final center = Offset(
    canvasWidth / 2,
    showLabel ? labelArea + baseCanvas / 2 : baseCanvas / 2,
  );
  final radius = selected ? 96.0 : 86.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(
    recorder,
    Rect.fromLTWH(0, 0, canvasWidth, canvasHeight),
  );

  if (moving) {
    canvas.drawCircle(
      center,
      radius + 13,
      Paint()
        ..color = color.withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(course * math.pi / 180);
    final outline =
        Path()
          ..moveTo(0, -126)
          ..lineTo(22, -92)
          ..lineTo(-22, -92)
          ..close();
    canvas.drawPath(
      outline,
      Paint()
        ..color = background.withValues(alpha: 0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, -120)
        ..lineTo(16, -96)
        ..lineTo(-16, -96)
        ..close(),
      Paint()..color = color,
    );
    canvas.restore();
  }

  if (selected) {
    canvas.drawCircle(
      center,
      radius + 10,
      Paint()
        ..color = color.withValues(alpha: 0.32)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
  }

  canvas.drawCircle(
    center,
    radius,
    Paint()
      ..color = Colors.black.withValues(alpha: 0.38)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
  );
  canvas.drawCircle(center, radius, Paint()..color = background);
  canvas.drawCircle(
    center,
    radius - (selected ? 3 : 2),
    Paint()
      ..color = color.withValues(alpha: selected ? 0.92 : 0.66)
      ..style = PaintingStyle.stroke
      ..strokeWidth = selected ? 6 : 4,
  );

  final glyph = vehicleMarkerGlyph(device);
  if (vehicleImage != null) {
    final imageSize = Size(
      vehicleImage.width.toDouble(),
      vehicleImage.height.toDouble(),
    );
    final destinationSize = radius * 2 * 0.78;
    final fitted = applyBoxFit(
      BoxFit.contain,
      imageSize,
      Size.square(destinationSize),
    );
    final source = Alignment.center.inscribe(
      fitted.source,
      Offset.zero & imageSize,
    );
    final destination = Alignment.center.inscribe(
      fitted.destination,
      Rect.fromCenter(
        center: center,
        width: destinationSize,
        height: destinationSize,
      ),
    );
    canvas.drawImageRect(
      vehicleImage,
      source,
      destination,
      Paint()..filterQuality = FilterQuality.medium,
    );
  } else {
    final painter = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(glyph.codePoint),
        style: TextStyle(
          fontFamily: glyph.fontFamily,
          package: glyph.fontPackage,
          fontSize: selected ? 104 : 88,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
  }

  final dotRadius = selected ? 20.0 : 17.0;
  final dotCenter = center + Offset(radius * 0.64, radius * 0.64);
  canvas.drawCircle(dotCenter, dotRadius + 5, Paint()..color = background);
  canvas.drawCircle(dotCenter, dotRadius, Paint()..color = color);

  if (showLabel && labelPainter != null) {
    final pillCenter = Offset(canvasWidth / 2, 34);
    final pillRect = Rect.fromCenter(
      center: pillCenter,
      width: pillWidth,
      height: 48,
    );
    final pointerY = pillRect.bottom + 12;
    final path =
        Path()
          ..addRRect(
            RRect.fromRectAndRadius(pillRect, const Radius.circular(24)),
          )
          ..moveTo(pillCenter.dx - 9, pillRect.bottom - 1)
          ..lineTo(pillCenter.dx, pointerY)
          ..lineTo(pillCenter.dx + 9, pillRect.bottom - 1)
          ..close();
    canvas.drawShadow(path, Colors.black, 8, true);
    canvas.drawPath(path, Paint()..color = background.withValues(alpha: 0.97));
    canvas.drawRRect(
      RRect.fromRectAndRadius(pillRect, const Radius.circular(24)),
      Paint()
        ..color = color.withValues(alpha: 0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    final pointer =
        Path()
          ..moveTo(pillCenter.dx - 9, pillRect.bottom - 1)
          ..lineTo(pillCenter.dx, pointerY)
          ..lineTo(pillCenter.dx + 9, pillRect.bottom - 1)
          ..close();
    canvas.drawPath(
      pointer,
      Paint()..color = background.withValues(alpha: 0.97),
    );
    canvas.drawLine(
      Offset(pillCenter.dx - 9, pillRect.bottom),
      Offset(pillCenter.dx, pointerY),
      Paint()
        ..color = color.withValues(alpha: 0.92)
        ..strokeWidth = 2.5,
    );
    canvas.drawLine(
      Offset(pillCenter.dx, pointerY),
      Offset(pillCenter.dx + 9, pillRect.bottom),
      Paint()
        ..color = color.withValues(alpha: 0.92)
        ..strokeWidth = 2.5,
    );
    labelPainter.paint(
      canvas,
      Offset(
        pillCenter.dx - labelPainter.width / 2,
        pillCenter.dy - labelPainter.height / 2,
      ),
    );
  }

  final picture = recorder.endRecording();
  final image = await picture.toImage(
    canvasWidth.round(),
    canvasHeight.round(),
  );
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  if (data == null) {
    throw StateError('Não foi possível desenhar o marcador do veículo.');
  }

  final baseLogical = selected ? 84.0 : 58.0;
  final logicalScale = baseLogical / baseCanvas;
  return VehicleMarkerRender(
    bytes: data.buffer.asUint8List(),
    logicalWidth: canvasWidth * logicalScale,
    logicalHeight: canvasHeight * logicalScale,
  );
}

/// Versão pronta para o `Marker` do Google Maps.
Future<BitmapDescriptor> renderVehicleMarkerIcon({
  required Device device,
  required Color color,
  required Color background,
  required bool selected,
  required bool moving,
  required double course,
  String? label,
}) async {
  final render = await renderVehicleMarker(
    device: device,
    color: color,
    background: background,
    selected: selected,
    moving: moving,
    course: course,
    label: label,
  );
  return BitmapDescriptor.bytes(
    render.bytes,
    width: render.logicalWidth,
    height: render.logicalHeight,
  );
}

IconData vehicleMarkerGlyph(Device device) {
  switch (device.category) {
    case 'truck':
      return Icons.local_shipping_rounded;
    case 'motorcycle':
      return Icons.two_wheeler_rounded;
    case 'bus':
      return Icons.directions_bus_rounded;
    case 'bicycle':
      return Icons.pedal_bike_rounded;
    case 'van':
      return Icons.airport_shuttle_rounded;
    default:
      return Icons.directions_car_rounded;
  }
}

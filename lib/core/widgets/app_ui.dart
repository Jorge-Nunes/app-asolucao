import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:traccar_manager/core/models/device.dart';
import 'package:traccar_manager/core/models/position.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/app_type.dart';
import 'package:traccar_manager/core/widgets/app_bits.dart';
import 'package:traccar_manager/core/widgets/app_surface.dart';

export 'app_bits.dart'
    show
        AnimatedNumber,
        AppChip,
        AppEmptyState,
        AppSkeleton,
        AppStat,
        MiniBars,
        PulseDot,
        StatusPill;

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.md),
    this.color,
    this.borderColor,
    this.radius = AppRadius.lg,
    this.onTap,
    this.showBorder = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final double radius;
  final VoidCallback? onTap;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    return AppSurface(
      padding: padding,
      color: color,
      radius: radius,
      border: showBorder,
      borderColor: borderColor,
      onTap: onTap,
      child: child,
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.padding = const EdgeInsets.only(bottom: AppSpace.xs),
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return AppSectionHeader(
      title: title,
      actionLabel: actionLabel,
      onAction: onAction,
      padding: padding,
    );
  }
}

class MetricTile extends StatelessWidget {
  const MetricTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.accent,
    this.footnote,
    this.valueFontSize = 17,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color? accent;
  final String? footnote;
  final double valueFontSize;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final color = accent ?? tokens.text;
    return AppSurface(
      padding: const EdgeInsets.all(AppSpace.sm),
      radius: AppRadius.md,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: tokens.textTertiary),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppType.sans,
                    fontSize: 11,
                    height: 1.2,
                    fontWeight: FontWeight.w500,
                    color: tokens.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppType.mono,
              fontSize: valueFontSize,
              height: 1.15,
              fontWeight: FontWeight.w500,
              letterSpacing: -0.3,
              fontFeatures: AppType.tabular,
              color: color,
            ),
          ),
          if (footnote != null) ...[
            const SizedBox(height: 2),
            Text(
              footnote!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppType.sans,
                fontSize: 10,
                color: tokens.textTertiary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class PlateBadge extends StatelessWidget {
  const PlateBadge({super.key, required this.plate, this.height = 34});

  final String plate;
  final double height;

  @override
  Widget build(BuildContext context) {
    final text =
        plate.trim().isEmpty ? 'SEM PLACA' : plate.trim().toUpperCase();
    final width = height * 3.05;
    final headerHeight = height * 0.30;
    return Semantics(
      label: 'Placa $text',
      excludeSemantics: true,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: const Color(0xFFF8F8F3),
          borderRadius: BorderRadius.circular(height * 0.12),
          border: Border.all(color: const Color(0xFF1D1D1D), width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.22),
              blurRadius: 5,
              offset: const Offset(0, 1.5),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            Container(
              height: headerHeight,
              color: const Color(0xFF003399),
              padding: EdgeInsets.symmetric(horizontal: height * 0.08),
              child: Row(
                children: [
                  SizedBox(
                    width: height * 0.30,
                    height: headerHeight * 0.72,
                    child: CustomPaint(painter: _MercosulMarkPainter()),
                  ),
                  Expanded(
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'BRASIL',
                          style: TextStyle(
                            fontFamily: AppType.sans,
                            fontSize: height * 0.18,
                            fontWeight: FontWeight.w700,
                            letterSpacing: height * 0.05,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: height * 0.31,
                    height: headerHeight * 0.70,
                    child: CustomPaint(painter: _BrazilFlagPainter()),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  Positioned(
                    left: height * 0.10,
                    top: height * 0.08,
                    child: SizedBox(
                      width: height * 0.21,
                      height: height * 0.21,
                      child: CustomPaint(painter: _PlateCheckPainter()),
                    ),
                  ),
                  Positioned(
                    left: height * 0.10,
                    bottom: height * 0.04,
                    child: Text(
                      'BR',
                      style: TextStyle(
                        fontFamily: AppType.sans,
                        fontSize: height * 0.12,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF222222),
                      ),
                    ),
                  ),
                  Center(
                    child: Padding(
                      padding: EdgeInsets.only(
                        left: height * 0.38,
                        right: height * 0.08,
                        top: height * 0.02,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          text,
                          maxLines: 1,
                          style: TextStyle(
                            fontFamily: AppType.sans,
                            fontSize: height * 0.40,
                            height: 1,
                            fontWeight: FontWeight.w800,
                            letterSpacing: height * 0.035,
                            color: const Color(0xFF111111),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MercosulMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.height * 0.14
          ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromLTWH(
        0,
        size.height * 0.05,
        size.width * 0.58,
        size.height * 0.9,
      ),
      math.pi * 0.12,
      math.pi * 0.76,
      false,
      paint,
    );
    canvas.drawArc(
      Rect.fromLTWH(
        size.width * 0.42,
        size.height * 0.05,
        size.width * 0.58,
        size.height * 0.9,
      ),
      math.pi * 0.12,
      math.pi * 0.76,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BrazilFlagPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = const Color(0xFF009C3B));
    final diamond =
        Path()
          ..moveTo(size.width * 0.5, size.height * 0.08)
          ..lineTo(size.width * 0.94, size.height * 0.5)
          ..lineTo(size.width * 0.5, size.height * 0.92)
          ..lineTo(size.width * 0.06, size.height * 0.5)
          ..close();
    canvas.drawPath(diamond, Paint()..color = const Color(0xFFFFDF00));
    canvas.drawCircle(
      Offset(size.width * 0.5, size.height * 0.5),
      size.height * 0.22,
      Paint()..color = const Color(0xFF002776),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PlateCheckPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 3;
    final paint = Paint()..color = const Color(0xFF333333);
    for (var row = 0; row < 3; row++) {
      for (var col = 0; col < 3; col++) {
        if ((row + col) % 2 == 0) {
          canvas.drawRect(
            Rect.fromLTWH(col * cell, row * cell, cell, cell),
            paint,
          );
        }
      }
    }
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = const Color(0xFF333333)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class VehicleAvatar extends StatelessWidget {
  const VehicleAvatar({
    super.key,
    required this.device,
    this.position,
    this.size = 54,
    this.showStatus = true,
    this.plain = false,
    this.heading = false,
  });

  final Device device;
  final Position? position;
  final double size;
  final bool showStatus;
  final bool plain;
  final bool heading;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final online = device.status == 'online';
    final moving = position?.isMoving ?? false;
    final ringColor =
        online ? (moving ? tokens.moving : tokens.brand) : tokens.textTertiary;
    final asset = vehicleAssetFor(device);

    Widget image = Image.asset(
      asset,
      width: size * 0.78,
      height: size * 0.78,
      fit: BoxFit.contain,
      cacheWidth: math.max(64, (size * 3).round()),
      filterQuality: FilterQuality.medium,
      errorBuilder:
          (_, _, _) => Icon(
            vehicleIconFor(device),
            size: size * 0.46,
            color: tokens.textSecondary,
          ),
    );

    if (heading && position != null) {
      final angle = position!.course * math.pi / 180;
      image = Transform.rotate(angle: angle, child: image);
    }

    if (plain) {
      return SizedBox(width: size, height: size, child: Center(child: image));
    }

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.lerp(tokens.surface, tokens.text, 0.05)!,
                  tokens.surface,
                ],
              ),
              border: Border.all(
                color: ringColor.withValues(alpha: 0.55),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: ringColor.withValues(alpha: 0.10),
                  blurRadius: 16,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: Center(child: image),
          ),
          if (showStatus)
            Positioned(
              right: 1,
              bottom: 1,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: ringColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: tokens.background, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.isError = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      icon: icon,
      title: title,
      message: message,
      actionLabel: actionLabel,
      onAction: onAction,
      isError: isError,
    );
  }
}

String vehicleAssetFor(Device device) {
  final text = '${device.model ?? ''} ${device.name}'.toLowerCase();
  if (text.contains('pcx')) return 'assets/vehicles/PcxWhite.webp';
  if (text.contains('nmax')) return 'assets/vehicles/NmaxGrey.webp';
  if (text.contains('hornet')) return 'assets/vehicles/HornetBlack.webp';
  if (text.contains('mt-07') || text.contains('mt07')) {
    return 'assets/vehicles/Mt07Black.webp';
  }
  if (text.contains('xmax')) return 'assets/vehicles/XmaxWhite.webp';
  if (text.contains('xj6')) return 'assets/vehicles/Xj6Black.webp';
  if (text.contains('tracer')) return 'assets/vehicles/TracerBlack.webp';
  if (text.contains('xadv')) return 'assets/vehicles/XadvBlack.webp';
  if (text.contains('forza')) return 'assets/vehicles/ForzaWhite.webp';
  if (text.contains('sh 160') || text.contains('sh160')) {
    return 'assets/vehicles/ShWhite.webp';
  }
  final category = device.category?.toLowerCase() ?? '';
  final categoryAsset = switch (category) {
    'motorcycle' => 'assets/vehicles/motorcycle.webp',
    'scooter' => 'assets/vehicles/scooter.webp',
    'bicycle' => 'assets/vehicles/Bicycle.webp',
    'bus' => 'assets/vehicles/Bus.webp',
    'truck' => 'assets/vehicles/Truck.webp',
    'van' => 'assets/vehicles/van.webp',
    'pickup' => 'assets/vehicles/pickup.webp',
    _ => null,
  };
  if (categoryAsset != null) return categoryAsset;
  if (text.contains('bicycle') || text.contains('bike')) {
    return 'assets/vehicles/Bicycle.webp';
  }
  if (text.contains('bus') || text.contains('ônibus')) {
    return 'assets/vehicles/Bus.webp';
  }
  if (text.contains('truck') ||
      text.contains('caminhão') ||
      text.contains('scania') ||
      text.contains('delivery')) {
    return 'assets/vehicles/Truck.webp';
  }
  if (text.contains('pickup') || text.contains('hilux')) {
    return 'assets/vehicles/pickup.webp';
  }
  if (text.contains('van')) return 'assets/vehicles/van.webp';
  if (text.contains('scooter')) return 'assets/vehicles/scooter.webp';
  if (text.contains('motorcycle') || text.contains('moto')) {
    return 'assets/vehicles/motorcycle.webp';
  }
  return 'assets/vehicles/car.webp';
}

IconData vehicleIconFor(Device device) {
  switch (device.category) {
    case 'truck':
      return Icons.local_shipping_outlined;
    case 'motorcycle':
      return Icons.two_wheeler_outlined;
    case 'bus':
      return Icons.directions_bus_outlined;
    case 'bicycle':
      return Icons.pedal_bike_outlined;
    case 'van':
      return Icons.airport_shuttle_outlined;
    default:
      return Icons.directions_car_outlined;
  }
}

class QuickActionTile extends StatelessWidget {
  const QuickActionTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor,
    this.loading = false,
    this.semanticLabel,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? iconColor;
  final bool loading;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final enabled = onTap != null && !loading;
    final color =
        enabled
            ? (iconColor ?? tokens.text)
            : tokens.textTertiary.withValues(alpha: 0.5);
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel ?? label,
      child: AppSurface(
        onTap: enabled ? onTap : null,
        radius: AppRadius.md,
        padding: const EdgeInsets.symmetric(
          horizontal: 6,
          vertical: AppSpace.xs,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (loading)
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: color),
              )
            else
              Icon(icon, size: 22, color: color),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppType.sans,
                fontSize: 10.5,
                height: 1.15,
                fontWeight: FontWeight.w500,
                color: enabled ? tokens.textSecondary : color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

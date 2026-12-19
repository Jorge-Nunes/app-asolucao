import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:traccar_manager/core/motion/app_motion.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/app_type.dart';
import 'package:traccar_manager/core/widgets/app_bits.dart';

/// Anel de status da frota.
///
/// Mostra apenas Online x Offline, que são complementares. Em movimento e
/// parados são subconjuntos de online e aparecem na legenda ao lado, evitando
/// percentuais que somam mais de 100%.
class FleetStatusRing extends StatelessWidget {
  const FleetStatusRing({
    super.key,
    required this.online,
    required this.offline,
    this.size = 140,
    this.strokeWidth = 14,
  });

  final int online;
  final int offline;
  final double size;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final total = online + offline;
    final ratio = total == 0 ? 0.0 : online / total;

    return Semantics(
      label: '$online de $total veículos online',
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: ratio),
        duration: AppMotion.maybe(context, AppMotion.data),
        curve: AppMotion.easeOut,
        builder: (context, value, _) {
          return SizedBox.square(
            dimension: size,
            child: CustomPaint(
              painter: _FleetRingPainter(
                onlineRatio: value,
                trackColor: tokens.hairline.withValues(alpha: 0.55),
                onlineColor: tokens.moving,
                offlineColor: tokens.textTertiary.withValues(alpha: 0.5),
                strokeWidth: strokeWidth,
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedNumber(
                      value: online.toDouble(),
                      style: AppType.dataHero.copyWith(
                        fontSize: size * 0.23,
                        color: tokens.text,
                      ),
                    ),
                    Text(
                      'online',
                      style: TextStyle(
                        fontFamily: AppType.sans,
                        fontSize: 11,
                        height: 1.2,
                        fontWeight: FontWeight.w500,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _FleetRingPainter extends CustomPainter {
  const _FleetRingPainter({
    required this.onlineRatio,
    required this.trackColor,
    required this.onlineColor,
    required this.offlineColor,
    required this.strokeWidth,
  });

  final double onlineRatio;
  final Color trackColor;
  final Color onlineColor;
  final Color offlineColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - strokeWidth) / 2;
    if (radius <= 0) return;

    final trackPaint =
        Paint()
          ..color = trackColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    final ratio = onlineRatio.clamp(0.0, 1.0);
    if (ratio >= 0.999) {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = onlineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth,
      );
      return;
    }
    if (ratio <= 0.001) {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = offlineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth,
      );
      return;
    }

    final rect = Rect.fromCircle(center: center, radius: radius);
    const start = -math.pi / 2;

    // Os traços têm ponta arredondada: o vão precisa ser maior que a largura
    // do traço para não encostar na outra ponta.
    final gap = (strokeWidth / radius) * 1.15;
    final onlineSweep = 2 * math.pi * ratio;
    final offlineSweep = 2 * math.pi * (1 - ratio);

    final onlinePaint =
        Paint()
          ..color = onlineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      rect,
      start,
      math.max(0, onlineSweep - gap),
      false,
      onlinePaint,
    );

    final offlinePaint =
        Paint()
          ..color = offlineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      rect,
      start + onlineSweep,
      math.max(0, offlineSweep - gap),
      false,
      offlinePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _FleetRingPainter oldDelegate) {
    return oldDelegate.onlineRatio != onlineRatio ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.onlineColor != onlineColor ||
        oldDelegate.offlineColor != offlineColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

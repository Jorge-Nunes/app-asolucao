import 'package:flutter/material.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';

/// Fundo de marca compartilhado entre splash e login.
class BrandBackdrop extends StatelessWidget {
  const BrandBackdrop({super.key, this.glow = 0.06});

  final double glow;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Positioned.fill(
      child: IgnorePointer(
        child: CustomPaint(
          painter: _BrandBackdropPainter(
            primary: tokens.brand,
            background: tokens.background,
            gridColor:
                tokens.isLight
                    ? Colors.black.withValues(alpha: 0.04)
                    : Colors.white.withValues(alpha: 0.018),
            glow: glow,
          ),
        ),
      ),
    );
  }
}

class _BrandBackdropPainter extends CustomPainter {
  _BrandBackdropPainter({
    required this.primary,
    required this.background,
    required this.gridColor,
    required this.glow,
  });

  final Color primary;
  final Color background;
  final Color gridColor;
  final double glow;

  @override
  void paint(Canvas canvas, Size size) {
    final backgroundPaint =
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(background, primary, 0.025)!,
              background,
              background,
            ],
          ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, backgroundPaint);

    final glowPaint =
        Paint()
          ..shader = RadialGradient(
            colors: [primary.withValues(alpha: glow), Colors.transparent],
          ).createShader(
            Rect.fromCircle(
              center: Offset(size.width * 0.5, size.height * 0.05),
              radius: size.width * 0.9,
            ),
          );
    canvas.drawRect(Offset.zero & size, glowPaint);

    final gridPaint =
        Paint()
          ..color = gridColor
          ..strokeWidth = 1;
    for (var i = 0; i < 7; i++) {
      final y = size.height * (0.24 + i * 0.10);
      canvas.drawLine(
        Offset(-40, y),
        Offset(size.width + 40, y - size.height * 0.04),
        gridPaint,
      );
    }
    for (var i = 0; i < 5; i++) {
      final x = size.width * (i / 4);
      canvas.drawLine(
        Offset(x - size.width * 0.16, size.height),
        Offset(x + size.width * 0.12, 0),
        gridPaint,
      );
    }

    final dotPaint = Paint()..color = primary.withValues(alpha: 0.05);
    for (var i = 0; i < 18; i++) {
      final x = (i * 149.0) % size.width;
      final y = (i * 331.0) % size.height;
      canvas.drawCircle(Offset(x, y), 1.1, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _BrandBackdropPainter oldDelegate) =>
      oldDelegate.primary != primary ||
      oldDelegate.background != background ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.glow != glow;
}

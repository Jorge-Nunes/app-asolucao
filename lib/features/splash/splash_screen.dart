import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:traccar_manager/config/app_config.dart';
import 'package:traccar_manager/core/motion/app_motion.dart';
import 'package:traccar_manager/core/theme/app_theme.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/app_type.dart';
import 'package:traccar_manager/core/widgets/brand_backdrop.dart';
import 'package:traccar_manager/features/auth/login_screen.dart';

/// Primeira tela do app: marca + um veículo percorrendo a rota enquanto a
/// sessão e as preferências são preparadas.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  bool _scheduledExit = false;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _scheduledExit) return;
      _scheduledExit = true;
      final reduced = AppMotion.reduced(context);
      if (!reduced) _controller.forward();
      final delay =
          reduced
              ? const Duration(milliseconds: 900)
              : const Duration(milliseconds: 1850);
      Future<void>.delayed(delay, _openLogin);
    });
  }

  void _openLogin() {
    if (!mounted || _navigated) return;
    _navigated = true;
    Navigator.of(context).pushReplacement(_loginRoute());
  }

  Route<void> _loginRoute() {
    return PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 420),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder:
          (context, animation, secondaryAnimation) => const LoginScreen(),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: AppMotion.easeOut,
        );
        return FadeTransition(opacity: curved, child: child);
      },
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final reduced = AppMotion.reduced(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.overlayStyle(tokens),
      child: Scaffold(
        backgroundColor: tokens.background,
        body: Semantics(
          container: true,
          label: '${AppConfig.appName}. Preparando sua frota.',
          child: Stack(
            children: [
              const BrandBackdrop(glow: 0.08),
              SafeArea(
                child: Center(
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, _) {
                      final value = _controller.value;
                      final carProgress =
                          reduced
                              ? 1.0
                              : const Cubic(
                                0.65,
                                0,
                                0.35,
                                1,
                              ).transform(value.clamp(0.0, 1.0));

                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _BrandMark(tokens: tokens),
                          const SizedBox(height: AppSpace.lg),
                          Text(
                            AppConfig.appName,
                            textAlign: TextAlign.center,
                            style: Theme.of(
                              context,
                            ).textTheme.displayMedium?.copyWith(fontSize: 36),
                          ),
                          const SizedBox(height: AppSpace.xs),
                          Text(
                            'Rastreamento e gestão de frotas',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: tokens.textSecondary),
                          ),
                          const SizedBox(height: AppSpace.huge),
                          _CarJourney(
                            progress: carProgress,
                            tokens: tokens,
                            reduced: reduced,
                          ),
                          const SizedBox(height: AppSpace.md),
                          _LoadingLabel(
                            tokens: tokens,
                            value: reduced ? 1.0 : value,
                            reduced: reduced,
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 18,
                child: SafeArea(
                  top: false,
                  child: Text(
                    AppConfig.companyName,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: tokens.textTertiary,
                      fontSize: 10,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark({required this.tokens});

  final AppTokens tokens;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 98,
      height: 98,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: tokens.brand.withValues(alpha: 0.03),
        border: Border.all(color: tokens.brand.withValues(alpha: 0.10)),
        boxShadow: [
          BoxShadow(
            color: tokens.brand.withValues(alpha: 0.04),
            blurRadius: 48,
            spreadRadius: 4,
          ),
        ],
      ),
      child: Center(
        child: Image.asset(
          AppConfig.logoAsset,
          height: 66,
          fit: BoxFit.contain,
          errorBuilder:
              (_, _, _) =>
                  Icon(Icons.gps_fixed_rounded, size: 42, color: tokens.brand),
        ),
      ),
    );
  }
}

class _CarJourney extends StatelessWidget {
  const _CarJourney({
    required this.progress,
    required this.tokens,
    required this.reduced,
  });

  final double progress;
  final AppTokens tokens;
  final bool reduced;

  @override
  Widget build(BuildContext context) {
    const trackWidth = 300.0;
    const carWidth = 66.0;
    const startX = 16.0;
    const endX = trackWidth - 16.0;
    final centerX = startX + (endX - startX) * progress;
    final bob = reduced ? 0.0 : math.sin(progress * math.pi * 3) * 1.6;

    return SizedBox(
      width: trackWidth,
      height: 94,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 18,
            height: 22,
            child: CustomPaint(
              painter: _JourneyPainter(
                progress: progress,
                color: tokens.brand,
                muted: tokens.hairline,
              ),
            ),
          ),
          Positioned(
            left: centerX - 30,
            bottom: 4 + bob,
            child: Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    tokens.brand.withValues(alpha: 0.16),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: centerX - carWidth / 2,
            bottom: 10 + bob,
            child: Image.asset(
              'assets/vehicles/pickup.webp',
              width: carWidth,
              height: carWidth,
              fit: BoxFit.contain,
              cacheWidth: (carWidth * 3).round(),
              filterQuality: FilterQuality.medium,
              errorBuilder:
                  (_, _, _) => Icon(
                    Icons.directions_car_rounded,
                    size: 40,
                    color: tokens.brand,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _JourneyPainter extends CustomPainter {
  _JourneyPainter({
    required this.progress,
    required this.color,
    required this.muted,
  });

  final double progress;
  final Color color;
  final Color muted;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    const start = 16.0;
    final end = size.width - 16;
    final carX = start + (end - start) * progress;

    final dashed =
        Paint()
          ..color = muted
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round;
    const dash = 5.0;
    const gap = 7.0;
    for (var x = start; x < end; x += dash + gap) {
      canvas.drawLine(Offset(x, y), Offset(math.min(x + dash, end), y), dashed);
    }

    canvas.drawLine(
      Offset(start, y),
      Offset(carX, y),
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawCircle(Offset(start, y), 3, Paint()..color = color);
    canvas.drawCircle(
      Offset(end, y),
      5.5,
      Paint()
        ..color = color.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    canvas.drawCircle(Offset(end, y), 2, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _JourneyPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.muted != muted;
}

class _LoadingLabel extends StatelessWidget {
  const _LoadingLabel({
    required this.tokens,
    required this.value,
    required this.reduced,
  });

  final AppTokens tokens;
  final double value;
  final bool reduced;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Preparando sua frota',
          style: TextStyle(
            fontFamily: AppType.sans,
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: tokens.textSecondary,
          ),
        ),
        const SizedBox(width: 3),
        for (var i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.only(left: 2),
            child: Opacity(
              opacity:
                  reduced
                      ? 0.65
                      : (0.25 +
                          0.75 *
                              (0.5 +
                                  0.5 *
                                      math.sin(
                                        (value * 6) * math.pi + i * 0.9,
                                      ))),
              child: Container(
                width: 3,
                height: 3,
                decoration: BoxDecoration(
                  color: tokens.textSecondary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

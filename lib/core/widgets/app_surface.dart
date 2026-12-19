import 'package:flutter/material.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/widgets/app_pressable.dart';

/// Superfície padrão: camada de grafite com brilho interno, sem borda
/// obrigatória. Substitui o antigo "card com contorno".
class AppSurface extends StatelessWidget {
  const AppSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.md),
    this.radius = AppRadius.lg,
    this.color,
    this.border = false,
    this.borderColor,
    this.raised = false,
    this.onTap,
    this.onLongPress,
    this.pressScale = 0.995,
    this.clip = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final bool border;
  final Color? borderColor;
  final bool raised;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressScale;
  final bool clip;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final borderRadius = BorderRadius.circular(radius);
    final content = Padding(padding: padding, child: child);

    Widget body = DecoratedBox(
      decoration: tokens.decoration(
        radius: radius,
        border: border,
        borderColor: borderColor,
        raised: raised,
        color: color,
      ),
      child:
          clip
              ? ClipRRect(borderRadius: borderRadius, child: content)
              : content,
    );

    if (onTap != null || onLongPress != null) {
      body = AppPressable(
        onTap: onTap,
        onLongPress: onLongPress,
        scale: pressScale,
        borderRadius: borderRadius,
        haptic: false,
        child: body,
      );
    }
    return body;
  }
}

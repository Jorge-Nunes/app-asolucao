import 'package:flutter/material.dart';
import 'package:traccar_manager/core/motion/app_motion.dart';

/// Feedback de toque sem ripple: escala curta e, opcionalmente, haptic.
class AppPressable extends StatefulWidget {
  const AppPressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.97,
    this.borderRadius,
    this.haptic = true,
    this.enabled = true,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final BorderRadius? borderRadius;
  final bool haptic;
  final bool enabled;
  final String? semanticLabel;

  @override
  State<AppPressable> createState() => _AppPressableState();
}

class _AppPressableState extends State<AppPressable> {
  bool _pressed = false;

  bool get _interactive =>
      widget.enabled && (widget.onTap != null || widget.onLongPress != null);

  void _setPressed(bool value) {
    if (!_interactive || _pressed == value) return;
    setState(() => _pressed = value);
  }

  void _handleTap() {
    if (!_interactive || widget.onTap == null) return;
    if (widget.haptic) AppHaptics.tap();
    widget.onTap!();
  }

  void _handleLongPress() {
    if (!_interactive || widget.onLongPress == null) return;
    if (widget.haptic) AppHaptics.success();
    widget.onLongPress!();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: widget.onTap != null || widget.onLongPress != null,
      enabled: _interactive,
      label: widget.semanticLabel,
      child: AnimatedScale(
        scale: _pressed ? widget.scale : 1,
        duration: AppMotion.maybe(context, AppMotion.press),
        curve: AppMotion.easeOut,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: _interactive ? _handleTap : null,
            onLongPress: _interactive ? _handleLongPress : null,
            onTapDown: (_) => _setPressed(true),
            onTapUp: (_) => _setPressed(false),
            onTapCancel: () => _setPressed(false),
            splashFactory: NoSplash.splashFactory,
            highlightColor: Colors.transparent,
            hoverColor: Colors.transparent,
            customBorder:
                widget.borderRadius == null
                    ? null
                    : RoundedRectangleBorder(
                      borderRadius: widget.borderRadius!,
                    ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

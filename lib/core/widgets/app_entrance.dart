import 'package:flutter/material.dart';
import 'package:traccar_manager/core/motion/app_motion.dart';

/// Entrada em cascata para grupos pequenos (login, primeira carga da lista).
/// Roda uma única vez e nunca bloqueia a interação.
class AppEntrance extends StatefulWidget {
  const AppEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.offset = 12,
    this.duration = const Duration(milliseconds: 360),
    this.delayStep = AppMotion.stagger,
  });

  final Widget child;
  final int index;
  final double offset;
  final Duration duration;
  final Duration delayStep;

  @override
  State<AppEntrance> createState() => _AppEntranceState();
}

class _AppEntranceState extends State<AppEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: AppMotion.easeOut,
  );

  @override
  void initState() {
    super.initState();
    final delay = widget.delayStep * widget.index;
    Future<void>.delayed(delay, () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return widget.child;
    return AnimatedBuilder(
      animation: _curve,
      builder: (context, child) {
        return Opacity(
          opacity: _curve.value,
          child: Transform.translate(
            offset: Offset(0, widget.offset * (1 - _curve.value)),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

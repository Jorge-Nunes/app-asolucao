import 'package:flutter/material.dart';
import 'package:traccar_manager/core/motion/app_motion.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/app_type.dart';

/// Slide horizontal para ações deliberadas (bloqueio remoto).
class AppSlideToConfirm extends StatefulWidget {
  const AppSlideToConfirm({
    super.key,
    required this.label,
    required this.onConfirmed,
    required this.color,
    this.enabled = true,
    this.icon = Icons.lock_outline_rounded,
    this.height = 56,
  });

  final String label;
  final VoidCallback onConfirmed;
  final Color color;
  final bool enabled;
  final IconData icon;
  final double height;

  @override
  State<AppSlideToConfirm> createState() => _AppSlideToConfirmState();
}

class _AppSlideToConfirmState extends State<AppSlideToConfirm>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );
  bool _completed = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _complete() {
    if (_completed || !widget.enabled) return;
    _completed = true;
    AppHaptics.success();
    widget.onConfirmed();
  }

  void _update(double delta, double max) {
    if (!widget.enabled || _completed) return;
    final next = (_controller.value + delta / max).clamp(0.0, 1.0);
    _controller.value = next;
    if (next >= 0.9) _complete();
  }

  void _release() {
    if (_completed || !widget.enabled) return;
    _controller.animateTo(
      0,
      duration: const Duration(milliseconds: 220),
      curve: AppMotion.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final color = widget.enabled ? widget.color : tokens.textTertiary;
    final onColor =
        color.computeLuminance() > 0.5 ? tokens.background : Colors.white;
    final thumbSize = widget.height - 8;

    return Semantics(
      button: true,
      enabled: widget.enabled,
      label:
          widget.enabled
              ? '${widget.label}. Deslize para confirmar.'
              : 'Aguardando o veículo parar.',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxDrag = (constraints.maxWidth - thumbSize - 8).clamp(
            1.0,
            double.infinity,
          );
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragUpdate:
                widget.enabled
                    ? (details) => _update(details.delta.dx, maxDrag)
                    : null,
            onHorizontalDragEnd: widget.enabled ? (_) => _release() : null,
            onHorizontalDragCancel: widget.enabled ? _release : null,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final value = widget.enabled ? _controller.value : 0.0;
                return Container(
                  height: widget.height,
                  decoration: BoxDecoration(
                    color: tokens.surface,
                    borderRadius: BorderRadius.circular(widget.height / 2),
                    border: Border.all(color: color.withValues(alpha: 0.28)),
                  ),
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(widget.height / 2),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: value,
                            heightFactor: 1,
                            child: ColoredBox(
                              color: color.withValues(alpha: 0.14),
                            ),
                          ),
                        ),
                      ),
                      Center(
                        child: Opacity(
                          opacity: (1 - value * 1.4).clamp(0.0, 1.0),
                          child: Text(
                            widget.label,
                            style: TextStyle(
                              fontFamily: AppType.sans,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: color,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 4 + value * maxDrag,
                        child: Container(
                          width: thumbSize,
                          height: thumbSize,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: tokens.shadow.withValues(alpha: 0.30),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Icon(
                            widget.enabled
                                ? widget.icon
                                : Icons.hourglass_empty_rounded,
                            size: 20,
                            color: onColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

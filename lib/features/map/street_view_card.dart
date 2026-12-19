import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:traccar_manager/core/models/device.dart';
import 'package:traccar_manager/core/models/position.dart';
import 'package:traccar_manager/core/motion/app_motion.dart';
import 'package:traccar_manager/core/services/street_view_service.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/app_type.dart';
import 'package:traccar_manager/core/widgets/app_bits.dart';
import 'package:traccar_manager/core/widgets/app_buttons.dart';
import 'package:traccar_manager/core/widgets/app_chrome.dart';
import 'package:traccar_manager/core/widgets/app_pressable.dart';

typedef StreetViewLookCallback =
    void Function(double heading, double pitch, double fov);

class StreetViewCard extends StatefulWidget {
  const StreetViewCard({
    super.key,
    required this.device,
    required this.position,
    required this.imageBytes,
    required this.pano,
    required this.heading,
    required this.pitch,
    required this.fov,
    required this.loading,
    required this.unavailable,
    required this.error,
    required this.onClose,
    required this.onLook,
    required this.onLookEnd,
    required this.onResetLook,
    required this.onRetry,
    required this.onDetails,
  });

  final Device device;
  final Position? position;
  final Uint8List? imageBytes;
  final StreetViewPano? pano;
  final double heading;
  final double pitch;
  final double fov;
  final bool loading;
  final bool unavailable;
  final String? error;
  final VoidCallback onClose;
  final StreetViewLookCallback onLook;
  final StreetViewLookCallback onLookEnd;
  final VoidCallback onResetLook;
  final VoidCallback onRetry;
  final VoidCallback onDetails;

  @override
  State<StreetViewCard> createState() => _StreetViewCardState();
}

class _StreetViewCardState extends State<StreetViewCard> {
  static const _imageHeight = 166.0;

  late double _heading;
  late double _pitch;
  late double _fov;
  double _fovAtStart = 80;
  double _surfaceWidth = 320;
  bool _dragging = false;
  bool _lookChanged = false;

  @override
  void initState() {
    super.initState();
    _heading = widget.heading;
    _pitch = widget.pitch;
    _fov = widget.fov;
  }

  @override
  void didUpdateWidget(covariant StreetViewCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_dragging) return;
    _heading = widget.heading;
    _pitch = widget.pitch;
    _fov = widget.fov;
  }

  void _onScaleStart(ScaleStartDetails details) {
    _dragging = true;
    _lookChanged = false;
    _fovAtStart = _fov;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    if (widget.imageBytes == null) return;
    if (details.pointerCount >= 2) {
      final nextFov = (_fovAtStart / details.scale).clamp(50.0, 100.0);
      if ((nextFov - _fov).abs() < 0.2) return;
      setState(() {
        _fov = nextFov;
        _lookChanged = true;
      });
      widget.onLook(_heading, _pitch, _fov);
      return;
    }

    if (_surfaceWidth <= 0) return;
    final dx = details.focalPointDelta.dx / _surfaceWidth;
    final dy = details.focalPointDelta.dy / _imageHeight;
    if (dx.abs() < 0.0001 && dy.abs() < 0.0001) return;

    setState(() {
      _heading = (_heading - dx * _fov) % 360;
      _pitch = (_pitch - dy * _fov * 0.55).clamp(-35.0, 35.0);
      _lookChanged = true;
    });
    widget.onLook(_heading, _pitch, _fov);
  }

  void _onScaleEnd(ScaleEndDetails details) {
    if (!_dragging) return;
    _dragging = false;
    if (_lookChanged) {
      AppHaptics.tap();
      widget.onLookEnd(_heading, _pitch, _fov);
    }
  }

  void _resetLook() {
    AppHaptics.select();
    widget.onResetLook();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final moving = widget.position?.isMoving ?? false;
    final online = widget.device.status == 'online';
    final speed = widget.position?.speedKmh ?? 0;
    final status =
        !online
            ? 'Offline'
            : moving
            ? '${speed.round()} km/h'
            : 'Parado';
    final location =
        widget.position?.address?.isNotEmpty == true
            ? widget.position!.address!
            : widget.position == null
            ? 'Localização indisponível'
            : '${widget.position!.latitude.toStringAsFixed(5)}, '
                '${widget.position!.longitude.toStringAsFixed(5)}';
    final date = _imageDate(widget.pano?.date);

    return AppGlass(
      key: ValueKey('streetview-${widget.device.id}'),
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: tokens.brandSoft,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: tokens.brand.withValues(alpha: 0.20),
                  ),
                ),
                child: Icon(
                  Icons.streetview_rounded,
                  size: 19,
                  color: tokens.brand,
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Street View',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '${widget.device.name} · ${widget.device.plateOrFallback} · $status',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: tokens.textSecondary,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              AppIconButton(
                icon: Icons.close_rounded,
                iconSize: 18,
                tooltip: 'Fechar Street View',
                onPressed: widget.onClose,
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: SizedBox(
              height: _imageHeight,
              width: double.infinity,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  _surfaceWidth = constraints.maxWidth;
                  final hasImage = widget.imageBytes != null;
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onScaleStart: hasImage ? _onScaleStart : null,
                    onScaleUpdate: hasImage ? _onScaleUpdate : null,
                    onScaleEnd: hasImage ? _onScaleEnd : null,
                    onDoubleTap: hasImage ? _resetLook : null,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(color: tokens.surface),
                        if (hasImage)
                          Image.memory(
                            widget.imageBytes!,
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                            filterQuality: FilterQuality.medium,
                          ),
                        if (!hasImage && widget.loading)
                          const Center(
                            child: SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        if (!hasImage &&
                            !widget.loading &&
                            !widget.unavailable &&
                            widget.error == null)
                          _CoverageMessage(
                            icon: Icons.schedule_rounded,
                            title: 'Aguardando posição',
                            message:
                                'Assim que o rastreador enviar uma posição, o Street View aparece aqui.',
                            color: tokens.textSecondary,
                          ),
                        if (widget.unavailable)
                          _CoverageMessage(
                            icon: Icons.wrong_location_outlined,
                            title: 'Sem cobertura aqui',
                            message:
                                'O Street View volta a acompanhar quando o veículo entrar em uma via coberta.',
                            color: tokens.textSecondary,
                          ),
                        if (widget.error != null && !hasImage)
                          _CoverageMessage(
                            icon: Icons.cloud_off_rounded,
                            title: 'Não foi possível carregar',
                            message: widget.error!,
                            color: tokens.critical,
                            action: 'Tentar de novo',
                            onAction: widget.onRetry,
                          ),
                        if (hasImage)
                          Positioned(
                            top: 8,
                            left: 8,
                            child: StatusPill(
                              label: moving ? 'ACOMPANHANDO' : 'POSIÇÃO ATUAL',
                              color: moving ? tokens.moving : tokens.brand,
                              compact: true,
                            ),
                          ),
                        if (hasImage)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: IgnorePointer(
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(
                                  10,
                                  22,
                                  10,
                                  7,
                                ),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.transparent,
                                      Colors.black.withValues(alpha: 0.72),
                                    ],
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    if (date != null)
                                      Expanded(
                                        child: Text(
                                          'Imagem $date',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontFamily: AppType.sans,
                                            fontSize: 9,
                                            color: Colors.white.withValues(
                                              alpha: 0.78,
                                            ),
                                          ),
                                        ),
                                      )
                                    else
                                      const Spacer(),
                                    Text(
                                      '© Google',
                                      style: TextStyle(
                                        fontFamily: AppType.sans,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white.withValues(
                                          alpha: 0.92,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                Icons.location_on_outlined,
                size: 12,
                color: tokens.textTertiary,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  location,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: tokens.textSecondary,
                    fontSize: 10.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Icon(
                Icons.touch_app_outlined,
                size: 13,
                color: tokens.textTertiary,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  'Arraste · pinça',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: tokens.textTertiary,
                    fontSize: 10,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _HeadingBadge(heading: _heading, onTap: _resetLook),
              const SizedBox(width: 6),
              AppButton(
                label: 'Detalhes',
                variant: AppButtonVariant.secondary,
                height: 38,
                expand: false,
                onPressed: widget.onDetails,
              ),
            ],
          ),
        ],
      ),
    );
  }

  String? _imageDate(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final parts = raw.split('-');
    if (parts.length < 2) return raw;
    return '${parts[1]}/${parts[0]}';
  }
}

class _HeadingBadge extends StatelessWidget {
  const _HeadingBadge({required this.heading, required this.onTap});

  final double heading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Tooltip(
      message: 'Voltar ao rumo do veículo e ao zoom padrão',
      child: AppPressable(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        scale: 0.96,
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(
            color: tokens.brandSoft,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: Border.all(color: tokens.brand.withValues(alpha: 0.22)),
          ),
          child: Row(
            children: [
              Transform.rotate(
                angle: heading * 3.141592653589793 / 180,
                child: Icon(
                  Icons.navigation_rounded,
                  size: 15,
                  color: tokens.brand,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                '${heading.round() % 360}° ${_cardinal(heading)}',
                style: AppType.dataSmall.copyWith(
                  fontSize: 11,
                  color: tokens.brand,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _cardinal(double value) {
    const labels = ['N', 'NE', 'L', 'SE', 'S', 'SO', 'O', 'NO'];
    return labels[((value % 360) / 45).round() % 8];
  }
}

class _CoverageMessage extends StatelessWidget {
  const _CoverageMessage({
    required this.icon,
    required this.title,
    required this.message,
    required this.color,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final Color color;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      color: tokens.surface,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 22, color: color),
          const SizedBox(height: 5),
          Text(
            title,
            style: Theme.of(context).textTheme.titleSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 2),
          Text(
            message,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: tokens.textSecondary,
              fontSize: 10,
            ),
          ),
          if (action != null && onAction != null) ...[
            const SizedBox(height: 5),
            GestureDetector(
              onTap: onAction,
              child: Text(
                action!,
                style: TextStyle(
                  fontFamily: AppType.sans,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

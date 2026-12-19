import 'package:flutter/material.dart';
import 'package:traccar_manager/core/motion/app_motion.dart';
import 'package:traccar_manager/core/models/anchor_geofence.dart';
import 'package:traccar_manager/core/models/device.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/app_type.dart';
import 'package:traccar_manager/core/widgets/app_buttons.dart';
import 'package:traccar_manager/core/widgets/app_pressable.dart';
import 'package:traccar_manager/core/widgets/app_surface.dart';

Future<double?> showAnchorRadiusSheet(
  BuildContext context, {
  required Device device,
  double initialRadius = 300,
}) {
  final tokens = AppTokens.of(context);
  return showModalBottomSheet<double>(
    context: context,
    backgroundColor: tokens.raised,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder:
        (_) => _AnchorRadiusSheet(device: device, initialRadius: initialRadius),
  );
}

class _AnchorRadiusSheet extends StatefulWidget {
  const _AnchorRadiusSheet({required this.device, required this.initialRadius});

  final Device device;
  final double initialRadius;

  @override
  State<_AnchorRadiusSheet> createState() => _AnchorRadiusSheetState();
}

class _AnchorRadiusSheetState extends State<_AnchorRadiusSheet> {
  late double _radius = widget.initialRadius.clamp(50, 2000);

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.lg,
          0,
          AppSpace.lg,
          AppSpace.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Criar cerca âncora',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Defina a zona de proteção ao redor do veículo. Você será '
              'alertado se ele sair desta área.',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: tokens.textSecondary),
            ),
            const SizedBox(height: AppSpace.md),
            AppSurface(
              padding: const EdgeInsets.all(AppSpace.sm),
              radius: AppRadius.md,
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: tokens.warning.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.anchor_rounded,
                      size: 20,
                      color: tokens.warning,
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.device.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Text(
                          widget.device.plateOrFallback,
                          style: TextStyle(
                            fontFamily: AppType.sans,
                            fontSize: 11,
                            color: tokens.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.xl),
            Center(
              child: Column(
                children: [
                  Text(
                    '${_radius.round()}',
                    style: AppType.dataHero.copyWith(
                      fontSize: 52,
                      color: tokens.text,
                    ),
                  ),
                  Text(
                    'metros de raio',
                    style: TextStyle(
                      fontFamily: AppType.sans,
                      fontSize: 12,
                      color: tokens.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Slider(
              value: _radius,
              min: 50,
              max: 2000,
              divisions: 39,
              label: '${_radius.round()} m',
              onChanged: (value) => setState(() => _radius = value),
            ),
            Row(
              children: [
                for (
                  var i = 0;
                  i < const [100.0, 300.0, 500.0, 1000.0].length;
                  i++
                ) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: _AnchorPreset(
                      label:
                          '${const [100.0, 300.0, 500.0, 1000.0][i].round()} m',
                      selected:
                          _radius == const [100.0, 300.0, 500.0, 1000.0][i],
                      onTap: () {
                        AppHaptics.select();
                        setState(
                          () =>
                              _radius = const [100.0, 300.0, 500.0, 1000.0][i],
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpace.md),
            Text(
              'Dica: 300 m cobre o entorno imediato do veículo. Aumente para '
              'pátios maiores ou operações em rodovia.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: tokens.textTertiary,
                fontSize: 11,
                height: 1.4,
              ),
            ),
            const SizedBox(height: AppSpace.lg),
            AppButton(
              label: 'Criar âncora',
              icon: Icons.anchor_rounded,
              onPressed: () => Navigator.of(context).pop(_radius),
            ),
          ],
        ),
      ),
    );
  }
}

Future<bool?> showAnchorDetailsSheet(
  BuildContext context, {
  required Device device,
  required AnchorGeofence anchor,
}) {
  final tokens = AppTokens.of(context);
  return showModalBottomSheet<bool>(
    context: context,
    backgroundColor: tokens.raised,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) {
      final sheetTokens = AppTokens.of(ctx);
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.lg,
            0,
            AppSpace.lg,
            AppSpace.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: sheetTokens.critical.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      Icons.anchor_rounded,
                      size: 23,
                      color: sheetTokens.critical,
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Âncora ativa',
                          style: Theme.of(ctx).textTheme.headlineSmall,
                        ),
                        Text(
                          '${device.name} · ${device.plateOrFallback}',
                          style: TextStyle(
                            fontFamily: AppType.sans,
                            fontSize: 11,
                            color: sheetTokens.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.md),
              AppSurface(
                padding: const EdgeInsets.all(AppSpace.sm),
                radius: AppRadius.md,
                child: Row(
                  children: [
                    Text(
                      '${anchor.radiusMeters.round()}',
                      style: AppType.dataLarge.copyWith(
                        color: sheetTokens.critical,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'm',
                      style: TextStyle(
                        fontFamily: AppType.sans,
                        fontSize: 11,
                        color: sheetTokens.textTertiary,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${anchor.center.latitude.toStringAsFixed(5)}, '
                      '${anchor.center.longitude.toStringAsFixed(5)}',
                      style: TextStyle(
                        fontFamily: AppType.mono,
                        fontSize: 10,
                        color: sheetTokens.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.sm),
              Text(
                'O veículo é monitorado ao sair desta área. A âncora pode ser '
                'usada como alternativa ao bloqueio remoto.',
                style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                  color: sheetTokens.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: AppSpace.lg),
              AppButton(
                label: 'Remover âncora',
                icon: Icons.delete_outline_rounded,
                variant: AppButtonVariant.destructive,
                onPressed: () => Navigator.of(ctx).pop(true),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _AnchorPreset extends StatelessWidget {
  const _AnchorPreset({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return AppPressable(
      onTap: onTap,
      haptic: false,
      scale: 0.96,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Container(
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? null : tokens.surface,
          gradient:
              selected
                  ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [tokens.brandFill, tokens.brandDeep],
                  )
                  : null,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(
            color: selected ? tokens.brandDeep : tokens.hairline,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: AppType.sans,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: selected ? tokens.onBrand : tokens.textSecondary,
          ),
        ),
      ),
    );
  }
}

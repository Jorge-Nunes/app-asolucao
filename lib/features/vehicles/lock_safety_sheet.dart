import 'package:flutter/material.dart';
import 'package:traccar_manager/core/models/anchor_geofence.dart';
import 'package:traccar_manager/core/models/device.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/app_type.dart';
import 'package:traccar_manager/core/widgets/app_buttons.dart';
import 'package:traccar_manager/core/widgets/app_slide_to_confirm.dart';
import 'package:traccar_manager/core/widgets/app_surface.dart';

/// Retorna `anchor` para abrir a cerca âncora ou `block` quando o slide
/// de bloqueio é concluído.
Future<String?> showLockSafetySheet(
  BuildContext context, {
  required Device device,
  required AnchorGeofence? anchor,
  required bool moving,
  required double? speedKmh,
}) {
  final tokens = AppTokens.of(context);
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: tokens.raised,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final sheetTokens = AppTokens.of(ctx);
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
                      Icons.warning_amber_rounded,
                      size: 22,
                      color: sheetTokens.critical,
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Antes de bloquear',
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
                color: sheetTokens.critical.withValues(alpha: 0.06),
                border: true,
                borderColor: sheetTokens.critical.withValues(alpha: 0.20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'O bloqueio da ignição pode danificar o motor e a '
                      'transmissão, e expor o condutor a riscos. Nunca bloqueie '
                      'com o veículo em movimento.',
                      style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                        color: sheetTokens.text,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: AppSpace.xs),
                    Text(
                      'Para proteger o veículo sem imobilizá-lo, prefira a cerca '
                      'âncora.',
                      style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                        color: sheetTokens.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.sm),
              AppSurface(
                padding: const EdgeInsets.all(AppSpace.sm),
                radius: AppRadius.md,
                border: true,
                borderColor: sheetTokens.hairline,
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: sheetTokens.warning.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.anchor_rounded,
                        size: 19,
                        color: sheetTokens.warning,
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            anchor == null
                                ? 'Cerca âncora'
                                : 'Âncora ativa · ${anchor.radiusMeters.round()} m',
                            style: Theme.of(ctx).textTheme.titleSmall,
                          ),
                          Text(
                            anchor == null
                                ? 'Proteja o veículo com uma zona virtual.'
                                : 'O veículo já está monitorado por uma âncora.',
                            style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                              color: sheetTokens.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    AppButton(
                      label: anchor == null ? 'Criar' : 'Ver',
                      variant: AppButtonVariant.secondary,
                      height: 38,
                      expand: false,
                      onPressed: () => Navigator.of(ctx).pop('anchor'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.lg),
              if (moving) ...[
                Row(
                  children: [
                    Icon(
                      Icons.speed_rounded,
                      size: 16,
                      color: sheetTokens.warning,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        'Veículo em movimento'
                        '${speedKmh == null ? '' : ' · ${speedKmh.round()} km/h'}. '
                        'O bloqueio fica indisponível até o veículo parar.',
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                          color: sheetTokens.warning,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.sm),
                AppButton(
                  label: 'Entendi',
                  variant: AppButtonVariant.secondary,
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ] else ...[
                AppSlideToConfirm(
                  label: 'Deslize para bloquear',
                  color: sheetTokens.critical,
                  icon: Icons.lock_rounded,
                  onConfirmed: () => Navigator.of(ctx).pop('block'),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

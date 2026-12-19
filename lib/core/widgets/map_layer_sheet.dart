import 'package:flutter/material.dart';
import 'package:traccar_manager/core/map/map_style.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/app_type.dart';
import 'package:traccar_manager/core/widgets/app_buttons.dart';
import 'package:traccar_manager/core/widgets/app_surface.dart';
import 'package:traccar_manager/core/motion/app_motion.dart';

/// Resultado da folha de camadas do mapa.
class MapLayerSettings {
  const MapLayerSettings({
    required this.style,
    required this.traffic,
    required this.buildings,
  });

  final FleetMapStyle style;
  final bool traffic;
  final bool buildings;
}

/// Abre o seletor de mapa base (e, opcionalmente, sobreposições).
///
/// Usado tanto pelo mapa ao vivo quanto pelo replay de trajetos para manter a
/// mesma linguagem visual nas duas telas.
Future<MapLayerSettings?> showMapLayerSheet(
  BuildContext context, {
  required FleetMapStyle initialStyle,
  bool traffic = false,
  bool buildings = true,
  bool includeOverlays = true,
  String title = 'Camadas do mapa',
  String description = 'Mapas Google com as camadas disponíveis pelo SDK.',
}) async {
  final tokens = AppTokens.of(context);
  return showModalBottomSheet<MapLayerSettings>(
    context: context,
    backgroundColor: tokens.raised,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      var style = initialStyle;
      var trafficValue = traffic;
      var buildingsValue = buildings;
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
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
                  Text(title, style: Theme.of(ctx).textTheme.headlineMedium),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                      color: sheetTokens.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                  _sheetSectionLabel(sheetTokens, 'MAPA BASE'),
                  const SizedBox(height: 6),
                  ...FleetMapStyle.values.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.xs),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          AppHaptics.select();
                          setSheetState(() => style = item);
                        },
                        child: AppSurface(
                          color: style == item ? sheetTokens.brandSoft : null,
                          border: true,
                          borderColor:
                              style == item
                                  ? sheetTokens.brand.withValues(alpha: 0.30)
                                  : sheetTokens.hairline,
                          radius: AppRadius.md,
                          padding: const EdgeInsets.all(AppSpace.sm),
                          child: Row(
                            children: [
                              Icon(
                                item.icon,
                                size: 20,
                                color:
                                    style == item
                                        ? sheetTokens.brand
                                        : sheetTokens.textSecondary,
                              ),
                              const SizedBox(width: AppSpace.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.label,
                                      style:
                                          Theme.of(ctx).textTheme.titleMedium,
                                    ),
                                    Text(
                                      item.subtitle,
                                      style: Theme.of(
                                        ctx,
                                      ).textTheme.bodySmall?.copyWith(
                                        color: sheetTokens.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (style == item)
                                Icon(
                                  Icons.check_circle_rounded,
                                  size: 18,
                                  color: sheetTokens.brand,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (includeOverlays) ...[
                    const SizedBox(height: AppSpace.sm),
                    _sheetSectionLabel(sheetTokens, 'SOBREPOSIÇÕES'),
                    const SizedBox(height: 6),
                    _MapLayerToggle(
                      icon: Icons.traffic_outlined,
                      title: 'Trânsito ao vivo',
                      subtitle: 'Fluxo e lentidão sobre o mapa base',
                      value: trafficValue,
                      onChanged: (value) {
                        AppHaptics.select();
                        setSheetState(() => trafficValue = value);
                      },
                    ),
                    const SizedBox(height: 6),
                    _MapLayerToggle(
                      icon: Icons.apartment_rounded,
                      title: 'Edifícios 3D',
                      subtitle: 'Volumes de edifícios em zoom aproximado',
                      value: buildingsValue,
                      onChanged: (value) {
                        AppHaptics.select();
                        setSheetState(() => buildingsValue = value);
                      },
                    ),
                  ],
                  const SizedBox(height: AppSpace.md),
                  AppButton(
                    label: includeOverlays ? 'Aplicar camadas' : 'Aplicar mapa',
                    icon: Icons.check_rounded,
                    height: 48,
                    onPressed: () {
                      Navigator.pop(
                        ctx,
                        MapLayerSettings(
                          style: style,
                          traffic: trafficValue,
                          buildings: buildingsValue,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

Widget _sheetSectionLabel(AppTokens tokens, String label) {
  return Text(
    label,
    style: AppType.dataSmall.copyWith(
      fontSize: 9,
      letterSpacing: 1.2,
      color: tokens.textTertiary,
    ),
  );
}

class _MapLayerToggle extends StatelessWidget {
  const _MapLayerToggle({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return AppSurface(
      border: true,
      borderColor: tokens.hairline,
      radius: AppRadius.md,
      padding: const EdgeInsets.fromLTRB(AppSpace.sm, 7, 8, 7),
      child: Row(
        children: [
          Icon(
            icon,
            size: 20,
            color: value ? tokens.brand : tokens.textSecondary,
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                Text(
                  subtitle,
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
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeThumbColor: tokens.brand,
            activeTrackColor: tokens.brandSoft,
          ),
        ],
      ),
    );
  }
}

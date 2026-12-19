import 'package:flutter/material.dart';
import 'package:traccar_manager/core/models/device.dart';
import 'package:traccar_manager/core/models/position.dart';
import 'package:traccar_manager/core/motion/app_motion.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/app_type.dart';
import 'package:traccar_manager/core/utils/formatters.dart';
import 'package:traccar_manager/core/widgets/app_buttons.dart';
import 'package:traccar_manager/core/widgets/app_chrome.dart';
import 'package:traccar_manager/core/widgets/app_pressable.dart';
import 'package:traccar_manager/core/widgets/app_ui.dart';

/// Card contextual do veículo no mapa.
///
/// Recolhido, resume o estado e oferece a ação principal. Expandido, acrescenta
/// endereço, atalhos e âncora. Em telas altas o mapa abre o card expandido; em
/// telas pequenas ele começa recolhido para preservar a área do mapa.
class VehicleCard extends StatelessWidget {
  const VehicleCard({
    super.key,
    required this.device,
    required this.position,
    required this.expanded,
    this.allowExpanded = true,
    required this.followSelected,
    required this.trailVisible,
    required this.anchorRadius,
    required this.onExpandedChanged,
    required this.onClose,
    required this.onFollow,
    required this.onTrail,
    required this.onReplay,
    required this.onAlerts,
    required this.onDetails,
    required this.onFocus,
  });

  final Device device;
  final Position? position;
  final bool expanded;
  final bool allowExpanded;
  final bool followSelected;
  final bool trailVisible;
  final double? anchorRadius;

  final ValueChanged<bool> onExpandedChanged;
  final VoidCallback onClose;
  final VoidCallback onFollow;
  final VoidCallback onTrail;
  final VoidCallback onReplay;
  final VoidCallback onAlerts;
  final VoidCallback onDetails;
  final VoidCallback onFocus;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final moving = position?.isMoving ?? false;
    final online = device.status == 'online';
    final velocity = position?.speedKmh ?? 0;
    final ignition = position?.ignition;
    final lastUpdate = position?.fixTime ?? device.lastUpdate;
    final offlineColor = _offlineColor(tokens, lastUpdate);
    final statusColor =
        online ? (moving ? tokens.moving : tokens.brand) : offlineColor;
    final statusLabel =
        online ? (moving ? 'Em movimento' : 'Parado') : 'Offline';
    final isExpanded = allowExpanded && expanded;

    return AppGlass(
      padding: const EdgeInsets.fromLTRB(14, 4, 10, 10),
      child: AnimatedSize(
        duration: AppMotion.maybe(context, AppMotion.medium),
        curve: AppMotion.easeOut,
        alignment: Alignment.bottomCenter,
        clipBehavior: Clip.hardEdge,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (allowExpanded) _buildCardHandle(tokens, isExpanded),
            Row(
              children: [
                VehicleAvatar(device: device, position: position, size: 46),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        device.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          PlateBadge(plate: device.plateOrFallback, height: 24),
                          StatusPill(
                            label: statusLabel,
                            color: statusColor,
                            compact: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _lastUpdateLabel(online, lastUpdate),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppType.sans,
                          fontSize: 9.5,
                          color: tokens.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                AppIconButton(
                  icon: Icons.close_rounded,
                  iconSize: 18,
                  tooltip: 'Fechar',
                  onPressed: onClose,
                ),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            Row(
              children: [
                Expanded(
                  flex: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Velocidade',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: tokens.textTertiary,
                          fontSize: 10,
                        ),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              '${velocity.round()}',
                              style: AppType.dataLarge.copyWith(
                                fontSize: 30,
                                color: moving ? tokens.moving : tokens.text,
                              ),
                            ),
                            const SizedBox(width: 3),
                            Text(
                              'km/h',
                              style: Theme.of(
                                context,
                              ).textTheme.bodySmall?.copyWith(
                                color: tokens.textTertiary,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                _metricDivider(tokens),
                Expanded(flex: 4, child: _buildBatteryMetric(context, tokens)),
                _metricDivider(tokens),
                Expanded(
                  flex: 4,
                  child: _mapMetric(
                    context,
                    tokens,
                    icon: Icons.power_settings_new_rounded,
                    label: 'Ignição',
                    value:
                        position == null
                            ? '—'
                            : (ignition == true ? 'Ligada' : 'Desligada'),
                  ),
                ),
              ],
            ),
            if (!online) ...[
              const SizedBox(height: AppSpace.xs),
              _buildOfflineBanner(tokens, lastUpdate, offlineColor),
            ],
            if (isExpanded) ...[
              const SizedBox(height: 4),
              _buildLocationRow(context, tokens),
              const SizedBox(height: 4),
              _buildActionGrid(context),
              if (anchorRadius != null) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.anchor_rounded,
                      size: 13,
                      color: tokens.critical,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Âncora ativa · ${anchorRadius!.round()} m',
                      style: TextStyle(
                        fontFamily: AppType.sans,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: tokens.critical,
                      ),
                    ),
                  ],
                ),
              ],
            ],
            const SizedBox(height: AppSpace.sm),
            AppButton(
              label: 'Ver detalhes',
              trailingIcon: Icons.arrow_forward_rounded,
              height: 46,
              onPressed: onDetails,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionGrid(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _VehicleActionTile(
                icon:
                    followSelected
                        ? Icons.gps_fixed_rounded
                        : Icons.gps_not_fixed_rounded,
                label: followSelected ? 'Seguindo' : 'Seguir',
                selected: followSelected,
                onTap: onFollow,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _VehicleActionTile(
                icon: Icons.timeline_rounded,
                label: 'Traço',
                selected: trailVisible,
                onTap: onTrail,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: _VehicleActionTile(
                icon: Icons.route_outlined,
                label: 'Trajeto',
                onTap: onReplay,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _VehicleActionTile(
                icon: Icons.notifications_none_rounded,
                label: 'Alertas',
                onTap: onAlerts,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCardHandle(AppTokens tokens, bool expanded) {
    return Semantics(
      label: expanded ? 'Recolher detalhes' : 'Expandir detalhes',
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onExpandedChanged(!expanded),
        onVerticalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (velocity < -80) onExpandedChanged(true);
          if (velocity > 80) onExpandedChanged(false);
        },
        child: SizedBox(
          height: 44,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: tokens.hairline,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                expanded
                    ? Icons.keyboard_arrow_down_rounded
                    : Icons.keyboard_arrow_up_rounded,
                size: 13,
                color: tokens.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _lastUpdateLabel(bool online, DateTime? lastUpdate) {
    if (lastUpdate == null) return 'Sem atualização';
    return online
        ? 'Atualizado ${relativeTime(lastUpdate)}'
        : 'Última leitura ${relativeTime(lastUpdate)}';
  }

  Color _offlineColor(AppTokens tokens, DateTime? lastUpdate) {
    if (lastUpdate == null) return tokens.critical;
    final age = DateTime.now().difference(lastUpdate.toLocal());
    return age.inHours >= 24 ? tokens.critical : tokens.warning;
  }

  Widget _buildOfflineBanner(
    AppTokens tokens,
    DateTime? lastUpdate,
    Color color,
  ) {
    final title =
        lastUpdate == null
            ? 'Sem comunicação'
            : 'Sem comunicação ${offlineAge(lastUpdate)}';
    final subtitle =
        lastUpdate == null
            ? 'O rastreador ainda não enviou uma posição.'
            : 'Última atualização: ${formatFullDateTime(lastUpdate)}';

    return AppPressable(
      onTap: onDetails,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: color.withValues(alpha: 0.28)),
        ),
        child: Row(
          children: [
            Icon(Icons.cloud_off_rounded, size: 18, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppType.sans,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppType.sans,
                      fontSize: 10.5,
                      color: tokens.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 16, color: color),
          ],
        ),
      ),
    );
  }

  Widget _buildLocationRow(BuildContext context, AppTokens tokens) {
    return Semantics(
      label: 'Centralizar ${device.name} no mapa',
      button: true,
      child: AppPressable(
        onTap: onFocus,
        haptic: false,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              Icon(
                Icons.location_on_outlined,
                size: 13,
                color: tokens.textTertiary,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  position?.address?.isNotEmpty == true
                      ? position!.address!
                      : 'Localização não informada pelo rastreador',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: tokens.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.my_location_rounded, size: 14, color: tokens.brand),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBatteryMetric(BuildContext context, AppTokens tokens) {
    final percent = position?.batteryLevelPercent;
    final display = position?.batteryDisplay ?? '—';
    final color =
        percent == null
            ? tokens.text
            : percent < 20
            ? tokens.critical
            : percent < 40
            ? tokens.warning
            : tokens.text;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.battery_charging_full_rounded,
              size: 11,
              color: tokens.textTertiary,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                'Bateria',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: tokens.textTertiary,
                  fontSize: 10,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          display,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.dataSmall.copyWith(
            fontSize: 13,
            color: percent == null ? tokens.text : color,
          ),
        ),
        if (percent != null) ...[
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: percent / 100,
              minHeight: 3,
              backgroundColor: tokens.hairline,
              color: color,
            ),
          ),
        ],
      ],
    );
  }

  Widget _metricDivider(AppTokens tokens) {
    return Container(
      width: 1,
      height: 42,
      margin: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
      color: tokens.hairline,
    );
  }

  Widget _mapMetric(
    BuildContext context,
    AppTokens tokens, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 11, color: tokens.textTertiary),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: tokens.textTertiary,
                  fontSize: 10,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.dataSmall.copyWith(fontSize: 13, color: tokens.text),
        ),
      ],
    );
  }
}

class _VehicleActionTile extends StatelessWidget {
  const _VehicleActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final iconColor = selected ? tokens.brand : tokens.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: AppPressable(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: AnimatedContainer(
          duration: AppMotion.maybe(context, AppMotion.fast),
          curve: AppMotion.easeOut,
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: selected ? tokens.brandSoft : tokens.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color:
                  selected
                      ? tokens.brand.withValues(alpha: 0.45)
                      : tokens.hairline,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 16, color: iconColor),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppType.sans,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: tokens.text,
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

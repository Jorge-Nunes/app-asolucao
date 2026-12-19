import 'dart:async';

import 'package:flutter/material.dart';
import 'package:traccar_manager/core/models/device.dart';
import 'package:traccar_manager/core/models/event.dart';
import 'package:traccar_manager/core/services/alerts_badge_service.dart';
import 'package:traccar_manager/core/services/app_navigation_controller.dart';
import 'package:traccar_manager/core/services/traccar_api_service.dart';
import 'package:traccar_manager/core/services/traccar_socket_service.dart';
import 'package:traccar_manager/core/motion/app_motion.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/app_type.dart';
import 'package:traccar_manager/core/utils/event_position.dart';
import 'package:traccar_manager/core/utils/formatters.dart';
import 'package:traccar_manager/core/widgets/app_buttons.dart';
import 'package:traccar_manager/core/widgets/app_chrome.dart';
import 'package:traccar_manager/core/widgets/app_pressable.dart';
import 'package:traccar_manager/core/widgets/app_surface.dart';
import 'package:traccar_manager/core/widgets/app_ui.dart';

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  final _api = TraccarApiService();
  final _socket = TraccarSocketService();

  List<Event> _events = [];
  Map<int, Device> _devices = {};
  bool _loading = true;
  String? _error;
  String _filter = 'all';
  int? _deviceFilterId;
  int _lastAlertsFilterRequest = 0;
  StreamSubscription<List<Event>>? _eventsSubscription;

  @override
  void initState() {
    super.initState();
    final controller = AppNavigationController.instance;
    _lastAlertsFilterRequest = controller.alertsFilterRequest;
    _deviceFilterId = controller.alertsDeviceId;
    controller.addListener(_onAlertFilterRequested);
    _eventsSubscription = _socket.eventsStream.listen((events) {
      if (!mounted || events.isEmpty) return;
      setState(() {
        final byId = {for (final event in _events) event.id: event};
        for (final event in events) {
          if (!_isIgnitionNotification(event)) continue;
          byId[event.id] = event;
        }
        _events =
            byId.values.toList()
              ..sort((a, b) => b.serverTime.compareTo(a.serverTime));
      });
      _syncBadge();
    });
    _load();
  }

  void _onAlertFilterRequested() {
    final controller = AppNavigationController.instance;
    if (controller.alertsFilterRequest == _lastAlertsFilterRequest) return;
    _lastAlertsFilterRequest = controller.alertsFilterRequest;
    if (!mounted) return;
    setState(() {
      _deviceFilterId = controller.alertsDeviceId;
      _filter = 'all';
    });
  }

  void _syncBadge() {
    if (AppNavigationController.instance.tab ==
        AppNavigationController.alertsTab) {
      unawaited(AlertsBadgeService.instance.markSeen());
    } else {
      unawaited(AlertsBadgeService.instance.syncEvents(_events));
    }
  }

  static bool _isIgnitionNotification(Event event) =>
      event.type == 'ignitionOn' || event.type == 'ignitionOff';

  @override
  void dispose() {
    AppNavigationController.instance.removeListener(_onAlertFilterRequested);
    _eventsSubscription?.cancel();
    super.dispose();
  }

  Future<void> _load({bool showSpinner = true}) async {
    if (showSpinner) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    final now = DateTime.now();
    try {
      final results = await Future.wait([
        _api.getDevices(),
        _api.getEvents(from: now.subtract(const Duration(days: 7)), to: now),
      ]);
      if (!mounted) return;
      final events =
          (results[1] as List<Event>).where(_isIgnitionNotification).toList();
      setState(() {
        _devices = {
          for (final device in results[0] as List<Device>) device.id: device,
        };
        _events = events;
        _loading = false;
        _error = null;
      });
      _syncBadge();
    } on TraccarApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Falha ao carregar alertas: $error';
      });
    }
  }

  Iterable<Event> get _scopedEvents {
    final deviceId = _deviceFilterId;
    if (deviceId == null) return _events;
    return _events.where((event) => event.deviceId == deviceId);
  }

  List<Event> get _filteredEvents {
    return _scopedEvents.where((event) {
      switch (_filter) {
        case 'on':
          return event.type == 'ignitionOn';
        case 'off':
          return event.type == 'ignitionOff';
        default:
          return true;
      }
    }).toList();
  }

  int _countWhere(bool Function(Event) test) =>
      _scopedEvents.where(test).length;

  String? get _deviceFilterName {
    final id = _deviceFilterId;
    if (id == null) return null;
    return _devices[id]?.name ?? 'Veículo $id';
  }

  String _deviceName(Event event) {
    final device = _devices[event.deviceId];
    return device?.name ?? 'Veículo ${event.deviceId}';
  }

  String _devicePlate(Event event) {
    return _devices[event.deviceId]?.plate ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Scaffold(
      backgroundColor: tokens.background,
      body: SafeArea(
        child: Column(
          children: [
            AppHeader(
              title: 'Notificações',
              meta:
                  _deviceFilterId == null
                      ? 'Ignição ligada e desligada · últimos 7 dias'
                      : '${_deviceFilterName!} · últimos 7 dias',
              actions: [
                AppIconButton(
                  icon: Icons.refresh_rounded,
                  tooltip: 'Atualizar notificações',
                  onPressed: () => _load(showSpinner: false),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: _buildSummary(tokens),
            ),
            if (_deviceFilterId != null) ...[
              const SizedBox(height: AppSpace.xs),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                child: _buildDeviceFilter(tokens),
              ),
            ],
            const SizedBox(height: AppSpace.sm),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                children: [
                  AppChip(
                    label: 'Todas',
                    count: _scopedEvents.length,
                    selected: _filter == 'all',
                    onTap: () => _setFilter('all'),
                  ),
                  const SizedBox(width: 6),
                  AppChip(
                    label: 'Ligada',
                    count: _countWhere((event) => event.type == 'ignitionOn'),
                    selected: _filter == 'on',
                    onTap: () => _setFilter('on'),
                  ),
                  const SizedBox(width: 6),
                  AppChip(
                    label: 'Desligada',
                    count: _countWhere((event) => event.type == 'ignitionOff'),
                    selected: _filter == 'off',
                    onTap: () => _setFilter('off'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Expanded(child: _buildList(tokens)),
          ],
        ),
      ),
    );
  }

  void _setFilter(String value) {
    if (_filter == value) return;
    AppHaptics.select();
    setState(() => _filter = value);
  }

  void _clearDeviceFilter() {
    AppHaptics.tap();
    setState(() {
      _deviceFilterId = null;
      _filter = 'all';
    });
    AppNavigationController.instance.clearAlertsDeviceFilter();
  }

  Widget _buildDeviceFilter(AppTokens tokens) {
    return AppSurface(
      padding: const EdgeInsets.fromLTRB(AppSpace.sm, 2, 4, 2),
      color: tokens.brandSoft,
      child: Row(
        children: [
          Icon(Icons.directions_car_rounded, size: 15, color: tokens.brand),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              'Alertas de ${_deviceFilterName ?? 'um veículo'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppType.sans,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: tokens.textSecondary,
              ),
            ),
          ),
          AppIconButton(
            icon: Icons.close_rounded,
            iconSize: 18,
            size: 44,
            tooltip: 'Mostrar todos os veículos',
            onPressed: _clearDeviceFilter,
          ),
        ],
      ),
    );
  }

  Widget _buildSummary(AppTokens tokens) {
    return AppSurface(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: AppSpace.sm),
      child: Row(
        children: [
          _SummaryCell(
            label: 'Ligada',
            value: _countWhere((event) => event.type == 'ignitionOn'),
            icon: Icons.power_settings_new_rounded,
            color: tokens.moving,
            onTap: () => _setFilter('on'),
          ),
          _SummaryCell(
            label: 'Desligada',
            value: _countWhere((event) => event.type == 'ignitionOff'),
            icon: Icons.power_off_rounded,
            color: tokens.warning,
            onTap: () => _setFilter('off'),
          ),
          _SummaryCell(
            label: 'Total',
            value: _scopedEvents.length,
            icon: Icons.notifications_none_rounded,
            color: tokens.brand,
            onTap: () => _setFilter('all'),
          ),
        ],
      ),
    );
  }

  Widget _buildList(AppTokens tokens) {
    if (_loading && _events.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.lg,
          AppSpace.md,
          AppSpace.lg,
          AppSpace.lg,
        ),
        children: const [
          _AlertSkeleton(),
          _AlertSkeleton(),
          _AlertSkeleton(),
          _AlertSkeleton(),
        ],
      );
    }
    if (_error != null && _events.isEmpty) {
      return EmptyState(
        icon: Icons.notifications_off_outlined,
        title: 'Notificações indisponíveis',
        message: _error!,
        actionLabel: 'Tentar novamente',
        onAction: _load,
        isError: true,
      );
    }
    final events = _filteredEvents;
    if (events.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _load(showSpinner: false),
        color: tokens.brand,
        backgroundColor: tokens.raised,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(height: MediaQuery.sizeOf(context).height * 0.12),
            EmptyState(
              icon: Icons.notifications_none_rounded,
              title:
                  _scopedEvents.isEmpty
                      ? (_deviceFilterId != null
                          ? 'Nenhuma notificação deste veículo'
                          : 'Nenhuma notificação de ignição')
                      : 'Nenhuma notificação neste filtro',
              message:
                  _scopedEvents.isEmpty
                      ? (_deviceFilterId != null
                          ? 'A ignição deste veículo não ligou nem desligou nos últimos 7 dias.'
                          : 'Quando a ignição do veículo ligar ou desligar, a notificação aparecerá aqui.')
                      : 'Escolha outra opção para ver as notificações.',
            ),
          ],
        ),
      );
    }

    final items = <Object>[];
    DateTime? lastDay;
    for (final event in events) {
      final day = DateUtils.dateOnly(event.serverTime.toLocal());
      if (lastDay == null || day != lastDay) {
        items.add(day);
        lastDay = day;
      }
      items.add(event);
    }

    return RefreshIndicator(
      onRefresh: () => _load(showSpinner: false),
      color: tokens.brand,
      backgroundColor: tokens.raised,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.lg,
          AppSpace.xs,
          AppSpace.lg,
          AppSpace.lg,
        ),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          if (item is DateTime) return _dateHeader(item, tokens);
          final event = item as Event;
          return _AlertRow(
            event: event,
            deviceName: _deviceName(event),
            plate: _devicePlate(event),
            message: _eventSubtitle(event),
            color: _eventColor(event, tokens),
            icon: _eventIcon(event.type),
            onTap: () => _showDetails(event),
          );
        },
      ),
    );
  }

  Widget _dateHeader(DateTime day, AppTokens tokens) {
    final today = DateUtils.dateOnly(DateTime.now());
    final label =
        day == today
            ? 'Hoje'
            : day == today.subtract(const Duration(days: 1))
            ? 'Ontem'
            : formatDay(day);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.md, bottom: AppSpace.xs),
      child: Row(
        children: [
          Text(
            label,
            style: AppType.eyebrow.copyWith(
              color: tokens.textSecondary,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: Divider(color: tokens.hairline)),
        ],
      ),
    );
  }

  Future<void> _showDetails(Event event) async {
    final device = _devices[event.deviceId];
    final tokens = AppTokens.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: tokens.raised,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        final sheetTokens = AppTokens.of(ctx);
        final color = _eventColor(event, sheetTokens);
        var openingMap = false;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              top: false,
              child: SingleChildScrollView(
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
                              color: color.withValues(alpha: 0.11),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              _eventIcon(event.type),
                              color: color,
                              size: 21,
                            ),
                          ),
                          const SizedBox(width: AppSpace.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  event.readableTitle,
                                  style: Theme.of(ctx).textTheme.headlineSmall,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  formatFullDateTime(event.serverTime),
                                  style: Theme.of(
                                    ctx,
                                  ).textTheme.bodySmall?.copyWith(
                                    color: sheetTokens.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.md),
                      _detailRow('Veículo', _deviceName(event)),
                      if (_devicePlate(event).isNotEmpty)
                        _detailRow('Placa', _devicePlate(event)),
                      _detailRow('Tipo', _eventTypeLabel(event.type)),
                      if (_eventSubtitle(event).isNotEmpty)
                        _detailRow('Detalhe', _eventSubtitle(event)),
                      if (device != null) ...[
                        const SizedBox(height: AppSpace.sm),
                        AppButton(
                          label: 'Abrir no mapa',
                          icon: Icons.map_outlined,
                          loading: openingMap,
                          onPressed:
                              openingMap
                                  ? null
                                  : () => _openEventOnMap(
                                    event,
                                    device,
                                    ctx,
                                    (value) =>
                                        setSheetState(() => openingMap = value),
                                  ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openEventOnMap(
    Event event,
    Device device,
    BuildContext sheetContext,
    ValueChanged<bool> setLoading,
  ) async {
    setLoading(true);
    ({double latitude, double longitude})? location;
    try {
      location = await _resolveEventLocation(event);
    } catch (_) {
      // Sem histórico acessível, abre o mapa na posição atual do veículo.
    }
    if (!mounted || !sheetContext.mounted) return;
    Navigator.pop(sheetContext);
    if (location != null) {
      AppNavigationController.instance.focusDeviceOnMap(
        device.id,
        latitude: location.latitude,
        longitude: location.longitude,
        at: event.serverTime,
      );
      return;
    }
    AppNavigationController.instance.focusDeviceOnMap(device.id);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Não foi possível recuperar a posição do alerta. '
          'Abrindo a posição atual do veículo.',
        ),
      ),
    );
  }

  Future<({double latitude, double longitude})?> _resolveEventLocation(
    Event event,
  ) async {
    final rawLatitude = event.attributes['latitude'];
    final rawLongitude = event.attributes['longitude'];
    if (rawLatitude is num && rawLongitude is num) {
      return (
        latitude: rawLatitude.toDouble(),
        longitude: rawLongitude.toDouble(),
      );
    }

    final from = event.serverTime.subtract(const Duration(minutes: 10));
    final to = event.serverTime.add(const Duration(minutes: 10));
    final route = await _api.getRouteHistory(event.deviceId, from, to);
    final position = closestPositionToEvent(event, route);
    if (position == null) return null;
    return (latitude: position.latitude, longitude: position.longitude);
  }

  Widget _detailRow(String label, String value) {
    final tokens = AppTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 76,
            child: Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: tokens.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: tokens.text,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _eventTypeLabel(String type) {
    return switch (type) {
      'ignitionOn' => 'Ignição ligada',
      'ignitionOff' => 'Ignição desligada',
      _ => type,
    };
  }

  String _eventSubtitle(Event event) {
    final message = event.attributes['message'];
    if (message is String && message.isNotEmpty) return message;
    final address = event.attributes['address'];
    if (address is String && address.isNotEmpty) return address;
    final speed = event.attributes['speed'];
    if (speed is num) return '${speed.toStringAsFixed(0)} km/h';
    return 'Evento registrado pelo rastreador';
  }

  IconData _eventIcon(String type) {
    if (type == 'ignitionOn') return Icons.power_settings_new_rounded;
    if (type == 'ignitionOff') return Icons.power_off_rounded;
    return Icons.notifications_none_rounded;
  }

  Color _eventColor(Event event, AppTokens tokens) {
    if (event.type == 'ignitionOn') return tokens.moving;
    if (event.type == 'ignitionOff') return tokens.warning;
    return tokens.textSecondary;
  }
}

class _SummaryCell extends StatelessWidget {
  const _SummaryCell({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final int value;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Expanded(
      child: AppPressable(
        onTap: onTap,
        haptic: false,
        scale: 0.97,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(height: 5),
              Text(
                '$value',
                style: AppType.dataMedium.copyWith(
                  fontSize: 19,
                  color: tokens.text,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: AppType.sans,
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: tokens.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AlertRow extends StatelessWidget {
  const _AlertRow({
    required this.event,
    required this.deviceName,
    required this.plate,
    required this.message,
    required this.color,
    required this.icon,
    required this.onTap,
  });

  final Event event;
  final String deviceName;
  final String plate;
  final String message;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Column(
      children: [
        AppPressable(
          onTap: onTap,
          haptic: false,
          scale: 0.995,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Icon(icon, size: 18, color: color),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              event.readableTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                          ),
                          const SizedBox(width: AppSpace.xs),
                          Text(
                            relativeTime(event.serverTime),
                            style: TextStyle(
                              fontFamily: AppType.sans,
                              fontSize: 10,
                              color: tokens.textTertiary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$deviceName${plate.isEmpty ? '' : ' • $plate'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: tokens.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                      if (message.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          message,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(
                            context,
                          ).textTheme.bodySmall?.copyWith(
                            color: tokens.textSecondary,
                            fontSize: 11,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: tokens.textTertiary,
                ),
              ],
            ),
          ),
        ),
        Divider(height: 1, color: tokens.hairline),
      ],
    );
  }
}

class _AlertSkeleton extends StatelessWidget {
  const _AlertSkeleton();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        children: [
          const AppSkeleton(width: 38, height: 38, radius: 12),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AppSkeleton(width: 180, height: 13),
                const SizedBox(height: 6),
                const AppSkeleton(width: 140, height: 10),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

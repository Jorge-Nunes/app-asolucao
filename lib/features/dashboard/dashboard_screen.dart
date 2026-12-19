import 'dart:async';

import 'package:flutter/material.dart';
import 'package:traccar_manager/config/app_config.dart';
import 'package:traccar_manager/core/models/device.dart';
import 'package:traccar_manager/core/models/event.dart';
import 'package:traccar_manager/core/models/position.dart';
import 'package:traccar_manager/core/motion/app_motion.dart';
import 'package:traccar_manager/core/routes/app_page_route.dart';
import 'package:traccar_manager/core/services/app_navigation_controller.dart';
import 'package:traccar_manager/core/services/session_user_store.dart';
import 'package:traccar_manager/core/services/traccar_api_service.dart';
import 'package:traccar_manager/core/services/traccar_socket_service.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/app_type.dart';
import 'package:traccar_manager/core/utils/fleet_stats.dart';
import 'package:traccar_manager/core/utils/formatters.dart';
import 'package:traccar_manager/core/widgets/app_bits.dart';
import 'package:traccar_manager/core/widgets/app_buttons.dart';
import 'package:traccar_manager/core/widgets/app_chrome.dart';
import 'package:traccar_manager/core/widgets/app_entrance.dart';
import 'package:traccar_manager/core/widgets/app_pressable.dart';
import 'package:traccar_manager/core/widgets/app_surface.dart';
import 'package:traccar_manager/core/widgets/user_avatar.dart';
import 'package:traccar_manager/features/dashboard/widgets/fleet_status_ring.dart';
import 'package:traccar_manager/features/profile/profile_screen.dart';

/// Primeira aba do app: resumo da frota em tempo real.
///
/// Regra dos números: total = online + offline e online = em movimento +
/// parados. O anel mostra apenas Online x Offline; movimento/parados entram
/// como detalhe, sem percentuais sobrepostos.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _api = TraccarApiService();
  final _socket = TraccarSocketService();

  List<Device> _devices = const [];
  Map<int, Position> _positions = const {};
  List<Event> _events = const [];
  String? _error;
  bool _loading = true;
  DateTime? _lastUpdated;
  SocketStatus _socketStatus = SocketStatus.disconnected;

  StreamSubscription<List<Position>>? _positionsSubscription;
  StreamSubscription<List<Device>>? _devicesSubscription;
  StreamSubscription<List<Event>>? _eventsSubscription;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _socketStatus = _socket.status.value;
    _socket.status.addListener(_handleSocketStatus);
    SessionUserStore.instance.addListener(_handleSessionUserChanged);
    unawaited(SessionUserStore.instance.ensureLoaded());
    _positionsSubscription = _socket.positionsStream.listen(_mergePositions);
    _devicesSubscription = _socket.devicesStream.listen(_mergeDevices);
    _eventsSubscription = _socket.eventsStream.listen(_mergeEvents);
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
    unawaited(_load());
  }

  @override
  void dispose() {
    _socket.status.removeListener(_handleSocketStatus);
    SessionUserStore.instance.removeListener(_handleSessionUserChanged);
    _positionsSubscription?.cancel();
    _devicesSubscription?.cancel();
    _eventsSubscription?.cancel();
    _clock?.cancel();
    super.dispose();
  }

  void _handleSessionUserChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _handleSocketStatus() {
    if (!mounted) return;
    setState(() => _socketStatus = _socket.status.value);
  }

  void _mergePositions(List<Position> positions) {
    if (!mounted || positions.isEmpty) return;
    setState(() {
      final next = Map<int, Position>.from(_positions);
      for (final position in positions) {
        next[position.deviceId] = position;
      }
      _positions = next;
      _lastUpdated = DateTime.now();
    });
  }

  void _mergeDevices(List<Device> devices) {
    if (!mounted || devices.isEmpty) return;
    setState(() {
      final byId = {for (final device in _devices) device.id: device};
      for (final device in devices) {
        byId[device.id] = device;
      }
      _devices = byId.values.toList();
      _lastUpdated = DateTime.now();
    });
  }

  void _mergeEvents(List<Event> events) {
    if (!mounted || events.isEmpty) return;
    final cutoff = DateTime.now().subtract(const Duration(hours: 24));
    final byId = {for (final event in _events) event.id: event};
    for (final event in events) {
      if (event.serverTime.isAfter(cutoff)) byId[event.id] = event;
    }
    final next =
        byId.values.toList()
          ..sort((a, b) => b.serverTime.compareTo(a.serverTime));
    setState(() {
      _events = next.take(100).toList();
      _lastUpdated = DateTime.now();
    });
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
      // Future.wait anexa os tratamentos de erro a todas as chamadas antes de
      // aguardar, evitando erros assíncronos soltos quando uma falha.
      final results = await Future.wait<dynamic>([
        _api.getDevices(),
        _api.getPositions(),
        _api.getEvents(from: now.subtract(const Duration(hours: 24)), to: now),
      ]);
      final devices = results[0] as List<Device>;
      final positions = results[1] as List<Position>;
      final events = results[2] as List<Event>;

      if (!mounted) return;
      final cutoff = now.subtract(const Duration(hours: 24));
      final sortedEvents =
          events.where((event) => event.serverTime.isAfter(cutoff)).toList()
            ..sort((a, b) => b.serverTime.compareTo(a.serverTime));

      setState(() {
        _devices = devices;
        _positions = {
          for (final position in positions) position.deviceId: position,
        };
        _events = sortedEvents.take(100).toList();
        _loading = false;
        _error = null;
        _lastUpdated = DateTime.now();
      });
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
        _error = 'Falha ao carregar o painel: $error';
      });
    }
  }

  FleetStats get _stats =>
      FleetStats.from(devices: _devices, positions: _positions);

  List<Event> get _recentEvents {
    var list =
        _events.where((event) => event.type != 'positionUpdate').toList();
    if (list.isEmpty) list = _events.toList();
    list.sort((a, b) => b.serverTime.compareTo(a.serverTime));
    return list.take(5).toList();
  }

  String _deviceName(int deviceId) {
    for (final device in _devices) {
      if (device.id == deviceId) {
        return device.name.isEmpty ? 'Veículo $deviceId' : device.name;
      }
    }
    return 'Veículo $deviceId';
  }

  void _openVehicles(String filter) {
    AppHaptics.select();
    AppNavigationController.instance.openVehicles(filter);
  }

  void _openAlerts() {
    AppHaptics.select();
    AppNavigationController.instance.selectTab(
      AppNavigationController.alertsTab,
    );
  }

  void _openSupport() {
    Navigator.of(context).push(
      AppPageRoute<void>(builder: (_) => const ProfileScreen(showBack: true)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final stats = _stats;
    final profile = SessionUserStore.instance.profile;
    final firstName = profile?.firstName;

    return Scaffold(
      backgroundColor: tokens.background,
      body: SafeArea(
        child: RefreshIndicator(
          color: tokens.brand,
          backgroundColor: tokens.surface,
          onRefresh: () => _load(showSpinner: false),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpace.screen,
              AppSpace.xs,
              AppSpace.screen,
              AppSpace.xxl,
            ),
            children: [
              AppHeader(
                eyebrow: '${AppConfig.appName.toUpperCase()} · TEMPO REAL',
                title: 'Painel',
                meta:
                    firstName == null
                        ? 'Sua frota em um só lugar.'
                        : 'Olá, $firstName. Sua frota em um só lugar.',
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                actions: [
                  AppIconButton(
                    icon: Icons.refresh_rounded,
                    tooltip: 'Atualizar painel',
                    onPressed: () => _load(showSpinner: false),
                  ),
                  const SizedBox(width: 4),
                  UserAvatar(
                    name: profile?.displayName ?? '',
                    avatarId: profile?.avatarId,
                    size: 44,
                    onTap: _openSupport,
                    semanticLabel: 'Abrir suporte e conta',
                  ),
                ],
              ),
              _buildLiveRow(tokens),
              const SizedBox(height: AppSpace.md),
              if (_loading && _devices.isEmpty)
                _buildLoading(tokens)
              else if (_error != null && _devices.isEmpty)
                _buildError(tokens)
              else ...[
                if (_error != null) _buildRefreshWarning(tokens),
                _buildKpis(tokens, stats),
                const SizedBox(height: AppSpace.md),
                AppEntrance(index: 4, child: _buildStatusCard(tokens, stats)),
                const SizedBox(height: AppSpace.xl),
                AppEntrance(index: 5, child: _buildActivity(tokens)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLiveRow(AppTokens tokens) {
    final (label, color) = switch (_socketStatus) {
      SocketStatus.connected => ('AO VIVO', tokens.moving),
      SocketStatus.connecting => ('CONECTANDO', tokens.warning),
      SocketStatus.reconnecting => ('RECONECTANDO', tokens.warning),
      SocketStatus.error => ('SEM TEMPO REAL', tokens.critical),
      SocketStatus.disconnected => ('OFFLINE', tokens.textTertiary),
    };
    return Row(
      children: [
        PulseDot(color: color, size: 5),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
            fontFamily: AppType.sans,
            fontSize: 10.5,
            height: 1.2,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.8,
            color: color,
          ),
        ),
        const Spacer(),
        Text(
          _lastUpdated == null
              ? 'Carregando…'
              : 'Atualizado ${relativeTime(_lastUpdated!)}',
          style: TextStyle(
            fontFamily: AppType.sans,
            fontSize: 10.5,
            height: 1.2,
            color: tokens.textTertiary,
          ),
        ),
      ],
    );
  }

  Widget _buildKpis(AppTokens tokens, FleetStats stats) {
    final cards = [
      _KpiData(
        label: 'Total de veículos',
        value: stats.total,
        icon: Icons.grid_view_rounded,
        color: tokens.brand,
        filter: 'all',
      ),
      _KpiData(
        label: 'Online agora',
        value: stats.online,
        icon: Icons.wifi_rounded,
        color: tokens.moving,
        filter: 'online',
      ),
      _KpiData(
        label: 'Em movimento',
        value: stats.moving,
        icon: Icons.directions_car_filled_rounded,
        color: tokens.info,
        filter: 'moving',
      ),
      _KpiData(
        label: 'Parados',
        value: stats.stopped,
        icon: Icons.local_parking_rounded,
        color: tokens.warning,
        filter: 'stopped',
      ),
    ];

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: AppEntrance(
                index: 0,
                child: _KpiCard(
                  data: cards[0],
                  onTap: () => _openVehicles(cards[0].filter),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppEntrance(
                index: 1,
                child: _KpiCard(
                  data: cards[1],
                  onTap: () => _openVehicles(cards[1].filter),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: AppEntrance(
                index: 2,
                child: _KpiCard(
                  data: cards[2],
                  onTap: () => _openVehicles(cards[2].filter),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppEntrance(
                index: 3,
                child: _KpiCard(
                  data: cards[3],
                  onTap: () => _openVehicles(cards[3].filter),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatusCard(AppTokens tokens, FleetStats stats) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppSectionHeader(title: 'Status da frota'),
        AppSurface(
          padding: const EdgeInsets.all(AppSpace.md),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final ring = FleetStatusRing(
                online: stats.online,
                offline: stats.offline,
              );
              final legend = _buildLegend(tokens, stats);
              if (constraints.maxWidth < 320) {
                return Column(
                  children: [
                    Center(child: ring),
                    const SizedBox(height: AppSpace.md),
                    legend,
                  ],
                );
              }
              return Row(
                children: [
                  ring,
                  const SizedBox(width: AppSpace.md),
                  Expanded(child: legend),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildLegend(AppTokens tokens, FleetStats stats) {
    final onlinePercent =
        stats.total == 0 ? 0 : (stats.online / stats.total * 100).round();
    final offlinePercent = stats.total == 0 ? 0 : 100 - onlinePercent;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _LegendRow(
          color: tokens.moving,
          label: 'Online',
          value: stats.online,
          percent: onlinePercent,
          onTap: () => _openVehicles('online'),
        ),
        const SizedBox(height: 4),
        _LegendRow(
          color: tokens.textTertiary.withValues(alpha: 0.55),
          label: 'Offline',
          value: stats.offline,
          percent: offlinePercent,
          onTap: () => _openVehicles('offline'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Divider(height: 1, color: tokens.hairline),
        ),
        _LegendSubRow(
          icon: Icons.directions_car_filled_rounded,
          color: tokens.info,
          label: 'Em movimento',
          value: stats.moving,
          onTap: () => _openVehicles('moving'),
        ),
        const SizedBox(height: 6),
        _LegendSubRow(
          icon: Icons.local_parking_rounded,
          color: tokens.warning,
          label: 'Parados',
          value: stats.stopped,
          onTap: () => _openVehicles('stopped'),
        ),
      ],
    );
  }

  Widget _buildActivity(AppTokens tokens) {
    final events = _recentEvents;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(
          title: 'Atividade recente',
          actionLabel: 'Ver todos',
          onAction: _openAlerts,
        ),
        AppSurface(
          padding: EdgeInsets.zero,
          child:
              events.isEmpty
                  ? Padding(
                    padding: const EdgeInsets.all(AppSpace.lg),
                    child: Row(
                      children: [
                        Icon(
                          Icons.check_circle_outline_rounded,
                          size: 20,
                          color: tokens.moving,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Nenhuma atividade nas últimas 24 horas.',
                            style: TextStyle(
                              fontFamily: AppType.sans,
                              fontSize: 12.5,
                              height: 1.35,
                              color: tokens.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                  : Column(
                    children: [
                      for (var index = 0; index < events.length; index++) ...[
                        if (index > 0)
                          Divider(
                            height: 1,
                            color: tokens.hairline,
                            indent: AppSpace.md,
                            endIndent: AppSpace.md,
                          ),
                        _ActivityRow(
                          event: events[index],
                          deviceName: _deviceName(events[index].deviceId),
                          onTap: _openAlerts,
                        ),
                      ],
                    ],
                  ),
        ),
      ],
    );
  }

  Widget _buildRefreshWarning(AppTokens tokens) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.sm,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: tokens.criticalSoft,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: tokens.critical.withValues(alpha: 0.22)),
        ),
        child: Row(
          children: [
            Icon(Icons.cloud_off_outlined, size: 16, color: tokens.critical),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Não foi possível atualizar agora.',
                style: TextStyle(
                  fontFamily: AppType.sans,
                  fontSize: 11.5,
                  height: 1.3,
                  color: tokens.text,
                ),
              ),
            ),
            AppPressable(
              onTap: () => _load(showSpinner: false),
              haptic: false,
              scale: 0.96,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(
                  'Tentar',
                  style: TextStyle(
                    fontFamily: AppType.sans,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: tokens.critical,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoading(AppTokens tokens) {
    return Column(
      children: [
        const Row(
          children: [
            Expanded(child: AppSkeleton(height: 126, radius: AppRadius.lg)),
            SizedBox(width: 10),
            Expanded(child: AppSkeleton(height: 126, radius: AppRadius.lg)),
          ],
        ),
        const SizedBox(height: 10),
        const Row(
          children: [
            Expanded(child: AppSkeleton(height: 126, radius: AppRadius.lg)),
            SizedBox(width: 10),
            Expanded(child: AppSkeleton(height: 126, radius: AppRadius.lg)),
          ],
        ),
        const SizedBox(height: AppSpace.md),
        const AppSkeleton(height: 196, radius: AppRadius.lg),
        const SizedBox(height: AppSpace.xl),
        AppSkeleton(height: 260, radius: AppRadius.lg),
      ],
    );
  }

  Widget _buildError(AppTokens tokens) {
    return SizedBox(
      height: 440,
      child: AppEmptyState(
        icon: Icons.cloud_off_outlined,
        title: 'Não foi possível carregar',
        message: _error ?? 'Tente novamente em instantes.',
        actionLabel: 'Tentar novamente',
        onAction: () => _load(),
        isError: true,
      ),
    );
  }
}

class _KpiData {
  const _KpiData({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.filter,
  });

  final String label;
  final int value;
  final IconData icon;
  final Color color;
  final String filter;
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({required this.data, required this.onTap});

  final _KpiData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return AppSurface(
      onTap: onTap,
      pressScale: 0.985,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: data.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: data.color.withValues(alpha: 0.18)),
                ),
                child: Icon(data.icon, size: 18, color: data.color),
              ),
              const Spacer(),
              Icon(
                Icons.north_east_rounded,
                size: 14,
                color: tokens.textTertiary,
              ),
            ],
          ),
          const SizedBox(height: 14),
          AnimatedNumber(
            value: data.value.toDouble(),
            style: AppType.dataHero.copyWith(fontSize: 30, color: tokens.text),
          ),
          const SizedBox(height: 2),
          Text(
            data.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppType.sans,
              fontSize: 11.5,
              height: 1.2,
              fontWeight: FontWeight.w500,
              color: tokens.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({
    required this.color,
    required this.label,
    required this.value,
    required this.percent,
    required this.onTap,
  });

  final Color color;
  final String label;
  final int value;
  final int percent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return AppPressable(
      onTap: onTap,
      haptic: false,
      scale: 0.98,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: AppType.sans,
                  fontSize: 12,
                  height: 1.2,
                  fontWeight: FontWeight.w500,
                  color: tokens.textSecondary,
                ),
              ),
            ),
            Text(
              '$value',
              style: AppType.dataSmall.copyWith(
                color: tokens.text,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 6),
            SizedBox(
              width: 34,
              child: Text(
                '$percent%',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontFamily: AppType.mono,
                  fontSize: 10.5,
                  height: 1.2,
                  fontFeatures: AppType.tabular,
                  color: tokens.textTertiary,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 14,
              color: tokens.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendSubRow extends StatelessWidget {
  const _LegendSubRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String label;
  final int value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return AppPressable(
      onTap: onTap,
      haptic: false,
      scale: 0.98,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: AppType.sans,
                  fontSize: 11.5,
                  height: 1.2,
                  color: tokens.textSecondary,
                ),
              ),
            ),
            Text(
              '$value',
              style: AppType.dataSmall.copyWith(
                color: tokens.text,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 24),
          ],
        ),
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({
    required this.event,
    required this.deviceName,
    required this.onTap,
  });

  final Event event;
  final String deviceName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final (icon, color) = _eventVisual(event, tokens);

    return AppPressable(
      onTap: onTap,
      haptic: false,
      scale: 0.99,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: AppSpace.sm,
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: color.withValues(alpha: 0.16)),
              ),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    deviceName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppType.sans,
                      fontSize: 13,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: tokens.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    event.readableTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppType.sans,
                      fontSize: 11.5,
                      height: 1.2,
                      color: tokens.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              relativeTime(event.serverTime),
              style: TextStyle(
                fontFamily: AppType.sans,
                fontSize: 10.5,
                height: 1.2,
                color: tokens.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

(IconData, Color) _eventVisual(Event event, AppTokens tokens) {
  return switch (event.type) {
    'deviceOnline' => (Icons.wifi_rounded, tokens.moving),
    'deviceOffline' => (Icons.wifi_off_rounded, tokens.textTertiary),
    'deviceMoving' => (Icons.directions_car_filled_rounded, tokens.info),
    'deviceStopped' => (Icons.local_parking_rounded, tokens.warning),
    'deviceOverspeed' => (Icons.speed_rounded, tokens.critical),
    'alarm' => (Icons.notification_important_rounded, tokens.critical),
    'geofenceEnter' => (Icons.login_rounded, tokens.info),
    'geofenceExit' => (Icons.logout_rounded, tokens.warning),
    'ignitionOn' => (Icons.power_settings_new_rounded, tokens.moving),
    'ignitionOff' => (Icons.power_off_rounded, tokens.textTertiary),
    'maintenance' => (Icons.build_rounded, tokens.warning),
    'driverChanged' => (Icons.swap_horiz_rounded, tokens.info),
    _ => (Icons.notifications_none_rounded, tokens.textSecondary),
  };
}

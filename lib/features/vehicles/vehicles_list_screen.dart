import 'dart:async';

import 'package:flutter/material.dart';
import 'package:traccar_manager/core/models/device.dart';
import 'package:traccar_manager/core/models/position.dart';
import 'package:traccar_manager/core/services/app_navigation_controller.dart';
import 'package:traccar_manager/core/services/traccar_api_service.dart';
import 'package:traccar_manager/core/services/traccar_socket_service.dart';
import 'package:traccar_manager/core/motion/app_motion.dart';
import 'package:traccar_manager/core/routes/app_page_route.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/app_type.dart';
import 'package:traccar_manager/core/utils/fleet_stats.dart';
import 'package:traccar_manager/core/utils/formatters.dart';
import 'package:traccar_manager/core/widgets/app_buttons.dart';
import 'package:traccar_manager/core/widgets/app_chrome.dart';
import 'package:traccar_manager/core/widgets/app_surface.dart';
import 'package:traccar_manager/core/widgets/app_ui.dart';
import 'package:traccar_manager/features/vehicles/vehicle_detail_screen.dart';

class VehiclesListScreen extends StatefulWidget {
  const VehiclesListScreen({super.key});

  @override
  State<VehiclesListScreen> createState() => _VehiclesListScreenState();
}

class _VehiclesListScreenState extends State<VehiclesListScreen> {
  final _api = TraccarApiService();
  final _socket = TraccarSocketService();
  final _searchController = TextEditingController();

  List<Device> _devices = [];
  Map<int, Position> _positions = {};
  bool _loading = true;
  String? _error;
  String _filter = 'all';
  String _query = '';
  late int _lastVehiclesFilterRequest;

  StreamSubscription<List<Position>>? _positionsSubscription;
  StreamSubscription<List<Device>>? _devicesSubscription;

  @override
  void initState() {
    super.initState();
    final navigation = AppNavigationController.instance;
    _lastVehiclesFilterRequest = navigation.vehiclesFilterRequest;
    final initialFilter = navigation.vehiclesFilter;
    if (initialFilter != null) _filter = initialFilter;
    navigation.addListener(_handleExternalFilter);
    _searchController.addListener(() {
      setState(() => _query = _searchController.text.trim().toLowerCase());
    });
    _positionsSubscription = _socket.positionsStream.listen((positions) {
      if (!mounted) return;
      setState(() {
        for (final position in positions) {
          _positions[position.deviceId] = position;
        }
      });
    });
    _devicesSubscription = _socket.devicesStream.listen((devices) {
      if (!mounted || devices.isEmpty) return;
      setState(() {
        final byId = {for (final device in _devices) device.id: device};
        for (final device in devices) {
          byId[device.id] = device;
        }
        _devices = byId.values.toList();
      });
    });
    _load();
  }

  @override
  void dispose() {
    AppNavigationController.instance.removeListener(_handleExternalFilter);
    _searchController.dispose();
    _positionsSubscription?.cancel();
    _devicesSubscription?.cancel();
    super.dispose();
  }

  void _handleExternalFilter() {
    final navigation = AppNavigationController.instance;
    if (navigation.vehiclesFilterRequest == _lastVehiclesFilterRequest) return;
    _lastVehiclesFilterRequest = navigation.vehiclesFilterRequest;
    final filter = navigation.vehiclesFilter;
    if (!mounted || filter == null) return;
    _searchController.clear();
    setState(() {
      _query = '';
      _filter = filter;
    });
  }

  Future<void> _load({bool showSpinner = true}) async {
    if (showSpinner) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final results = await Future.wait([
        _api.getDevices(),
        _api.getPositions(),
      ]);
      if (!mounted) return;
      setState(() {
        _devices = results[0] as List<Device>;
        _positions = {
          for (final position in (results[1] as List<Position>))
            position.deviceId: position,
        };
        _loading = false;
        _error = null;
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
        _error = 'Falha ao carregar veículos: $error';
      });
    }
  }

  List<Device> get _filteredDevices {
    final devices =
        _devices.where((device) {
          final position = _positions[device.id];
          if (_filter == 'online' && !FleetStats.isOnline(device)) {
            return false;
          }
          if (_filter == 'moving' && !FleetStats.isMoving(device, position)) {
            return false;
          }
          if (_filter == 'stopped' && !FleetStats.isStopped(device, position)) {
            return false;
          }
          if (_filter == 'offline' && FleetStats.isOnline(device)) {
            return false;
          }

          if (_query.isNotEmpty) {
            final haystack =
                [
                  device.name,
                  device.plate ?? '',
                  device.uniqueId,
                  device.model ?? '',
                  device.contact ?? '',
                ].join(' ').toLowerCase();
            if (!haystack.contains(_query)) return false;
          }
          return true;
        }).toList();

    devices.sort((a, b) {
      final aMoving = FleetStats.isMoving(a, _positions[a.id]);
      final bMoving = FleetStats.isMoving(b, _positions[b.id]);
      if (aMoving != bMoving) return aMoving ? -1 : 1;
      final aOnline = FleetStats.isOnline(a);
      final bOnline = FleetStats.isOnline(b);
      if (aOnline != bOnline) return aOnline ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return devices;
  }

  int get _movingCount =>
      _devices
          .where((device) => FleetStats.isMoving(device, _positions[device.id]))
          .length;

  int get _stoppedCount =>
      _devices
          .where(
            (device) => FleetStats.isStopped(device, _positions[device.id]),
          )
          .length;

  int get _onlineCount => _devices.where(FleetStats.isOnline).length;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Scaffold(
      backgroundColor: tokens.background,
      body: SafeArea(
        child: Column(
          children: [
            AppHeader(
              title: 'Frota',
              meta:
                  '${_devices.length} veículos · $_movingCount em movimento · $_onlineCount online',
              actions: [
                AppIconButton(
                  icon: Icons.refresh_rounded,
                  tooltip: 'Atualizar frota',
                  onPressed: () => _load(showSpinner: false),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                style: Theme.of(context).textTheme.bodyLarge,
                cursorColor: tokens.brand,
                decoration: InputDecoration(
                  hintText: 'Buscar por placa, modelo ou condutor',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon:
                      _query.isEmpty
                          ? null
                          : IconButton(
                            onPressed: _searchController.clear,
                            icon: const Icon(Icons.close_rounded, size: 18),
                          ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.md,
                    vertical: 14,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.xs),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                children: [
                  AppChip(
                    label: 'Todos',
                    count: _devices.length,
                    selected: _filter == 'all',
                    onTap: () => _setFilter('all'),
                  ),
                  const SizedBox(width: 6),
                  AppChip(
                    label: 'Online',
                    count: _onlineCount,
                    selected: _filter == 'online',
                    onTap: () => _setFilter('online'),
                  ),
                  const SizedBox(width: 6),
                  AppChip(
                    label: 'Em rota',
                    count: _movingCount,
                    selected: _filter == 'moving',
                    onTap: () => _setFilter('moving'),
                  ),
                  const SizedBox(width: 6),
                  AppChip(
                    label: 'Parados',
                    count: _stoppedCount,
                    selected: _filter == 'stopped',
                    onTap: () => _setFilter('stopped'),
                  ),
                  const SizedBox(width: 6),
                  AppChip(
                    label: 'Offline',
                    count: _devices.length - _onlineCount,
                    selected: _filter == 'offline',
                    onTap: () => _setFilter('offline'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.xxs),
            Expanded(child: _buildBody(tokens)),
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

  Widget _buildBody(AppTokens tokens) {
    if (_loading && _devices.isEmpty) {
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.lg,
          AppSpace.xs,
          AppSpace.lg,
          AppSpace.lg,
        ),
        itemCount: 5,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, _) => const _VehicleSkeleton(),
      );
    }
    if (_error != null && _devices.isEmpty) {
      return EmptyState(
        icon: Icons.cloud_off_outlined,
        title: 'Não foi possível carregar',
        message: _error!,
        actionLabel: 'Tentar novamente',
        onAction: _load,
        isError: true,
      );
    }
    final devices = _filteredDevices;
    if (devices.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _load(showSpinner: false),
        color: tokens.brand,
        backgroundColor: tokens.raised,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(height: MediaQuery.sizeOf(context).height * 0.14),
            EmptyState(
              icon: Icons.directions_car_outlined,
              title:
                  _devices.isEmpty
                      ? 'Nenhum veículo cadastrado'
                      : 'Nenhum veículo encontrado',
              message:
                  _devices.isEmpty
                      ? 'Cadastre dispositivos no servidor Traccar para vê-los aqui.'
                      : 'Ajuste a busca ou o filtro selecionado.',
              actionLabel: _devices.isEmpty ? 'Atualizar' : null,
              onAction: _devices.isEmpty ? _load : null,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _load(showSpinner: false),
      color: tokens.brand,
      backgroundColor: tokens.raised,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.lg,
          AppSpace.xs,
          AppSpace.lg,
          AppSpace.lg,
        ),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: devices.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final device = devices[index];
          return _VehicleCard(
            device: device,
            position: _positions[device.id],
            onTap: () => _openVehicle(device),
          );
        },
      ),
    );
  }

  Future<void> _openVehicle(Device device) async {
    AppHaptics.tap();
    await Navigator.of(context).push(
      AppPageRoute(
        builder:
            (_) => VehicleDetailScreen(
              device: device,
              position: _positions[device.id],
            ),
      ),
    );
    if (!mounted) return;
    _load(showSpinner: false);
  }
}

class _VehicleCard extends StatelessWidget {
  const _VehicleCard({
    required this.device,
    required this.position,
    required this.onTap,
  });

  final Device device;
  final Position? position;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final online = device.status == 'online';
    final moving = position?.isMoving ?? false;
    final battery = position?.batteryDisplay ?? '—';
    final ignition = position?.ignition;
    final speed = position?.speedKmh ?? 0;
    final lastUpdate = position?.fixTime ?? device.lastUpdate;
    final statusColor =
        online ? (moving ? tokens.moving : tokens.brand) : tokens.textTertiary;

    return AppSurface(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          VehicleAvatar(device: device, position: position, size: 52),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        device.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    PlateBadge(plate: device.plateOrFallback, height: 28),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        device.model ?? device.category ?? 'Veículo',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: tokens.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    Icon(
                      Icons.power_settings_new_rounded,
                      size: 12,
                      color:
                          ignition == true
                              ? tokens.moving
                              : tokens.textTertiary,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      position == null
                          ? 'Sem dados'
                          : (ignition == true ? 'Ligada' : 'Desligada'),
                      style: TextStyle(
                        fontFamily: AppType.sans,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color:
                            ignition == true
                                ? tokens.textSecondary
                                : tokens.textTertiary,
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Icon(
                      Icons.battery_charging_full_rounded,
                      size: 12,
                      color: tokens.textTertiary,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      battery,
                      style: AppType.dataSmall.copyWith(
                        fontSize: 11,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '${speed.round()}',
                    style: AppType.dataLarge.copyWith(
                      fontSize: 24,
                      color: moving ? tokens.moving : tokens.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Text(
                    'km/h',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: tokens.textTertiary,
                      fontSize: 8,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                online ? 'Online' : 'Offline',
                style: TextStyle(
                  fontFamily: AppType.sans,
                  fontSize: 9,
                  fontWeight: FontWeight.w500,
                  color: statusColor,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                lastUpdate == null ? '—' : relativeTime(lastUpdate),
                style: TextStyle(
                  fontFamily: AppType.sans,
                  fontSize: 9,
                  color: tokens.textTertiary,
                ),
              ),
            ],
          ),
          const SizedBox(width: 2),
          Icon(
            Icons.chevron_right_rounded,
            color: tokens.textTertiary,
            size: 18,
          ),
        ],
      ),
    );
  }
}

class _VehicleSkeleton extends StatelessWidget {
  const _VehicleSkeleton();

  @override
  Widget build(BuildContext context) {
    return AppSurface(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          const AppSkeleton(width: 52, height: 52, radius: 26),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AppSkeleton(width: 140, height: 14),
                const SizedBox(height: 8),
                const AppSkeleton(width: 190, height: 12),
                const SizedBox(height: 9),
                const AppSkeleton(width: 120, height: 10),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          const AppSkeleton(width: 44, height: 26),
        ],
      ),
    );
  }
}

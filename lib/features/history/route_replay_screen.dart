import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:traccar_manager/config/app_config.dart';
import 'package:traccar_manager/core/map/map_style.dart';
import 'package:traccar_manager/core/models/device.dart';
import 'package:traccar_manager/core/models/event.dart';
import 'package:traccar_manager/core/models/position.dart';
import 'package:traccar_manager/core/services/traccar_api_service.dart';
import 'package:traccar_manager/core/motion/app_motion.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/app_type.dart';
import 'package:traccar_manager/core/utils/formatters.dart';
import 'package:traccar_manager/core/utils/replay_timing.dart';
import 'package:traccar_manager/core/widgets/app_buttons.dart';
import 'package:traccar_manager/core/widgets/app_chrome.dart';
import 'package:traccar_manager/core/widgets/app_pressable.dart';
import 'package:traccar_manager/core/widgets/app_surface.dart';
import 'package:traccar_manager/core/widgets/map_layer_sheet.dart';
import 'package:traccar_manager/core/utils/trip_analysis.dart';
import 'package:traccar_manager/core/widgets/app_ui.dart';
import 'package:traccar_manager/features/map/vehicle_marker_icon.dart';

class RouteReplayScreen extends StatefulWidget {
  const RouteReplayScreen({super.key, this.initialDevice});

  final Device? initialDevice;

  @override
  State<RouteReplayScreen> createState() => _RouteReplayScreenState();
}

class _RouteReplayScreenState extends State<RouteReplayScreen>
    with SingleTickerProviderStateMixin {
  final _api = TraccarApiService();
  final _mapController = MapController();
  late final AnimationController _routeReveal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
    value: 1,
  );

  List<Device> _devices = [];
  Device? _selectedDevice;
  DateTime _periodStart = DateUtils.dateOnly(DateTime.now());
  DateTime _periodEnd = DateUtils.dateOnly(DateTime.now());
  List<Position> _route = [];
  List<Event> _events = [];
  TripAnalysis _analysis = TripAnalysis.empty;
  FleetMapStyle _mapStyle = FleetMapStyle.light;

  bool _loading = true;
  bool _playing = false;
  bool _mapReady = false;
  bool _fitted = false;
  double _progress = 0;
  double _speedMultiplier = 1;
  Timer? _timer;
  String? _error;

  final Map<String, Uint8List> _replayMarkerImages = {};
  final Set<String> _replayMarkerPending = {};

  @override
  void initState() {
    super.initState();
    _selectedDevice = widget.initialDevice;
    _bootstrap();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _routeReveal.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    try {
      final devices = await _api.getDevices();
      if (!mounted) return;
      var selected = _selectedDevice;
      selected ??= devices.isNotEmpty ? devices.first : null;
      if (selected != null &&
          !devices.any((device) => device.id == selected!.id)) {
        selected = devices.isNotEmpty ? devices.first : null;
      }
      setState(() {
        _devices = devices;
        _selectedDevice = selected;
      });
      if (selected != null) {
        await _loadRoute();
      } else {
        setState(() {
          _loading = false;
          _error = 'Nenhum veículo disponível para reproduzir trajetos.';
        });
      }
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

  DateTime get _rangeStart =>
      DateTime(_periodStart.year, _periodStart.month, _periodStart.day);

  DateTime get _rangeEnd => DateTime(
    _periodEnd.year,
    _periodEnd.month,
    _periodEnd.day,
  ).add(const Duration(days: 1)).subtract(const Duration(seconds: 1));

  bool get _singleDay => DateUtils.isSameDay(_periodStart, _periodEnd);

  String get _periodLabel {
    final today = DateUtils.dateOnly(DateTime.now());
    final yesterday = today.subtract(const Duration(days: 1));
    if (_singleDay) {
      if (DateUtils.isSameDay(_periodStart, today)) return 'Hoje';
      if (DateUtils.isSameDay(_periodStart, yesterday)) return 'Ontem';
      return formatDay(_periodStart);
    }
    if (DateUtils.isSameDay(
          _periodStart,
          today.subtract(const Duration(days: 6)),
        ) &&
        DateUtils.isSameDay(_periodEnd, today)) {
      return '7 dias';
    }
    if (DateUtils.isSameDay(
          _periodStart,
          today.subtract(const Duration(days: 29)),
        ) &&
        DateUtils.isSameDay(_periodEnd, today)) {
      return '30 dias';
    }
    if (_periodStart.year == _periodEnd.year) {
      return '${twoDigits(_periodStart.day)}/'
          '${twoDigits(_periodStart.month)} – ${formatDay(_periodEnd)}';
    }
    return '${_shortDate(_periodStart)} – ${_shortDate(_periodEnd)}';
  }

  String _shortDate(DateTime value) =>
      '${twoDigits(value.day)}/${twoDigits(value.month)}/'
      '${twoDigits(value.year % 100)}';

  String _formatRouteTime(DateTime value) =>
      _singleDay ? formatTime(value) : formatDayTime(value);

  Future<void> _loadRoute() async {
    final device = _selectedDevice;
    if (device == null) return;

    _timer?.cancel();
    setState(() {
      _loading = true;
      _playing = false;
      _progress = 0;
      _error = null;
      _fitted = false;
    });

    try {
      final route = await _api.getRouteHistory(
        device.id,
        _rangeStart,
        _rangeEnd,
      );
      var events = <Event>[];
      try {
        events = await _api.getEvents(
          from: _rangeStart,
          to: _rangeEnd,
          deviceId: device.id,
        );
        events =
            events
                .where(
                  (event) =>
                      event.type == 'ignitionOn' || event.type == 'ignitionOff',
                )
                .toList();
      } on TraccarApiException {
        // O trajeto ainda é útil mesmo se o endpoint de eventos negar acesso.
      }
      if (!mounted) return;
      setState(() {
        _route = route;
        _events = events;
        _analysis = analyzeTrip(route);
        _loading = false;
      });
      _routeReveal.value = 0;
      _routeReveal.forward();
      WidgetsBinding.instance.addPostFrameCallback((_) => _fitRoute());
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
        _error = 'Falha ao carregar o trajeto: $error';
      });
    }
  }

  void _fitRoute() {
    if (!_mapReady || _route.isEmpty) return;
    final points =
        _route
            .map((position) => LatLng(position.latitude, position.longitude))
            .toList();
    if (points.length == 1) {
      _mapController.move(points.first, 15);
    } else {
      _mapController.fitCamera(
        CameraFit.coordinates(
          coordinates: points,
          padding: const EdgeInsets.only(
            left: 42,
            right: 42,
            top: 150,
            bottom: 360,
          ),
          maxZoom: 15.5,
        ),
      );
    }
    _fitted = true;
  }

  Future<void> _pickMapStyle() async {
    final result = await showMapLayerSheet(
      context,
      initialStyle: _mapStyle,
      includeOverlays: false,
      title: 'Mapa do trajeto',
      description: 'Escolha o mapa base usado para desenhar o trajeto.',
    );
    if (result == null || !mounted) return;
    AppHaptics.select();
    setState(() => _mapStyle = result.style);
  }

  Position? get _currentPosition {
    if (_route.isEmpty) return null;
    final index =
        (_progress * (_route.length - 1))
            .round()
            .clamp(0, _route.length - 1)
            .toInt();
    return _route[index];
  }

  List<LatLng> _visibleRoutePoints(double t) {
    if (_route.isEmpty) return const [];
    if (t >= 1 || _route.length == 1) {
      return _route
          .map((position) => LatLng(position.latitude, position.longitude))
          .toList();
    }
    final exact = (t * (_route.length - 1)).clamp(0.0, _route.length - 1.0);
    final index = exact.floor();
    final points = <LatLng>[];
    for (var i = 0; i <= index; i++) {
      points.add(LatLng(_route[i].latitude, _route[i].longitude));
    }
    if (index < _route.length - 1) {
      final fraction = exact - index;
      final a = _route[index];
      final b = _route[index + 1];
      points.add(
        LatLng(
          a.latitude + (b.latitude - a.latitude) * fraction,
          a.longitude + (b.longitude - a.longitude) * fraction,
        ),
      );
    }
    return points;
  }

  void _togglePlay() {
    if (_route.isEmpty) return;
    if (_playing) {
      _pause();
    } else {
      if (_progress >= 1) _progress = 0;
      setState(() => _playing = true);
      _startTimer();
    }
  }

  /// Duração do replay em 1x, proporcional ao tempo em movimento do veículo.
  Duration get _replayDuration => replayDurationFor(_analysis);

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!mounted || !_playing) return;
      final baseSeconds = _replayDuration.inMilliseconds / 1000;
      final next = _progress + (0.2 / baseSeconds) * _speedMultiplier;
      if (next >= 1) {
        setState(() {
          _progress = 1;
          _playing = false;
        });
        _timer?.cancel();
      } else {
        setState(() => _progress = next);
      }
      _followCurrent();
    });
  }

  void _pause() {
    _timer?.cancel();
    setState(() => _playing = false);
  }

  void _followCurrent() {
    final position = _currentPosition;
    if (position == null || !_mapReady) return;
    final camera = _mapController.camera;
    _mapController.move(
      LatLng(position.latitude, position.longitude),
      math.max(camera.zoom, 14.5),
    );
  }

  Future<void> _pickPeriod() async {
    final tokens = AppTokens.of(context);
    final today = DateUtils.dateOnly(DateTime.now());
    final yesterday = today.subtract(const Duration(days: 1));
    final sevenDays = today.subtract(const Duration(days: 6));
    final thirtyDays = today.subtract(const Duration(days: 29));
    var start = _periodStart;
    var end = _periodEnd;

    final result = await showModalBottomSheet<DateTimeRange>(
      context: context,
      backgroundColor: tokens.raised,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final sheetTokens = AppTokens.of(ctx);

            Future<void> chooseDate({required bool isStart}) async {
              final picked = await showDatePicker(
                context: ctx,
                initialDate: isStart ? start : end,
                firstDate: DateTime(today.year - 2, today.month, today.day),
                lastDate: today,
                helpText: isStart ? 'Início do período' : 'Fim do período',
                cancelText: 'Cancelar',
                confirmText: 'Confirmar',
              );
              if (picked == null) return;
              final day = DateUtils.dateOnly(picked);
              setSheetState(() {
                if (isStart) {
                  start = day;
                  if (end.isBefore(start)) end = start;
                } else {
                  end = day;
                  if (start.isAfter(end)) start = end;
                }
              });
            }

            void applyPreset(DateTime presetStart, DateTime presetEnd) {
              AppHaptics.select();
              setSheetState(() {
                start = presetStart;
                end = presetEnd;
              });
            }

            AppChip preset(
              String label,
              DateTime presetStart,
              DateTime presetEnd,
            ) {
              final selected =
                  DateUtils.isSameDay(start, presetStart) &&
                  DateUtils.isSameDay(end, presetEnd);
              return AppChip(
                label: label,
                selected: selected,
                onTap: () => applyPreset(presetStart, presetEnd),
              );
            }

            Widget dateRow({
              required String label,
              required DateTime value,
              required VoidCallback onTap,
            }) {
              return AppPressable(
                onTap: onTap,
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: AppSurface(
                  border: true,
                  borderColor: sheetTokens.hairline,
                  radius: AppRadius.md,
                  padding: const EdgeInsets.all(AppSpace.sm),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_today_outlined,
                        size: 18,
                        color: sheetTokens.brand,
                      ),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              label,
                              style: Theme.of(ctx).textTheme.bodySmall
                                  ?.copyWith(color: sheetTokens.textSecondary),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              formatDay(value),
                              style: Theme.of(ctx).textTheme.titleMedium,
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: sheetTokens.textTertiary,
                      ),
                    ],
                  ),
                ),
              );
            }

            final days = end.difference(start).inDays + 1;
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
                      'Período do trajeto',
                      style: Theme.of(ctx).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Escolha um intervalo de até 2 anos para reproduzir o trajeto.',
                      style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                        color: sheetTokens.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpace.md),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        preset('Hoje', today, today),
                        preset('Ontem', yesterday, yesterday),
                        preset('7 dias', sevenDays, today),
                        preset('30 dias', thirtyDays, today),
                      ],
                    ),
                    const SizedBox(height: AppSpace.sm),
                    dateRow(
                      label: 'Início',
                      value: start,
                      onTap: () => chooseDate(isStart: true),
                    ),
                    const SizedBox(height: 6),
                    dateRow(
                      label: 'Fim',
                      value: end,
                      onTap: () => chooseDate(isStart: false),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      '$days ${days == 1 ? 'dia selecionado' : 'dias selecionados'}',
                      style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                        color: sheetTokens.textTertiary,
                      ),
                    ),
                    const SizedBox(height: AppSpace.md),
                    AppButton(
                      label: 'Ver trajeto',
                      icon: Icons.route_outlined,
                      height: 48,
                      onPressed: () {
                        Navigator.pop(
                          ctx,
                          DateTimeRange(start: start, end: end),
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

    if (result == null || !mounted) return;
    AppHaptics.select();
    setState(() {
      _periodStart = DateUtils.dateOnly(result.start);
      _periodEnd = DateUtils.dateOnly(result.end);
    });
    await _loadRoute();
  }

  Future<void> _pickDevice() async {
    if (_devices.isEmpty) return;
    final tokens = AppTokens.of(context);
    final selected = await showModalBottomSheet<Device>(
      context: context,
      backgroundColor: tokens.raised,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder:
          (ctx) => FractionallySizedBox(
            heightFactor: 0.9,
            child: _DevicePickerSheet(
              devices: _devices,
              selectedDevice: _selectedDevice,
            ),
          ),
    );
    if (selected == null || !mounted) return;
    setState(() => _selectedDevice = selected);
    await _loadRoute();
  }

  List<_TimelineEntry> get _timelineEntries {
    final entries = <_TimelineEntry>[];
    if (_route.isNotEmpty) {
      final start = _route.first;
      entries.add(
        _TimelineEntry(
          time: start.fixTime,
          title: 'Início do trajeto',
          subtitle: start.address ?? 'Ponto de partida',
          icon: Icons.play_arrow_rounded,
          color: AppConfig.accentGreen,
        ),
      );
      for (final stop in _analysis.stops) {
        entries.add(
          _TimelineEntry(
            time: stop.start,
            title: 'Parada de ${formatDuration(stop.duration)}',
            subtitle: stop.address ?? 'Parada registrada',
            icon: Icons.pause_rounded,
            color: AppConfig.primaryColor,
          ),
        );
      }
      for (final event in _events) {
        final type = event.type;
        if (type == 'deviceOnline' ||
            type == 'deviceOffline' ||
            type == 'deviceStopped') {
          continue;
        }
        entries.add(
          _TimelineEntry(
            time: event.serverTime,
            title: event.readableTitle,
            subtitle: _eventSubtitle(event),
            icon: _eventIcon(type),
            color: _eventColor(event),
          ),
        );
      }
      final end = _route.last;
      entries.add(
        _TimelineEntry(
          time: end.fixTime,
          title: 'Fim do trajeto',
          subtitle: end.address ?? 'Ponto de chegada',
          icon: Icons.flag_rounded,
          color: AppConfig.accentRed,
        ),
      );
    }
    entries.sort((a, b) => a.time.compareTo(b.time));
    return entries.take(40).toList();
  }

  String _eventSubtitle(Event event) {
    final message = event.attributes['message'];
    if (message is String && message.isNotEmpty) return message;
    final speed = event.attributes['speed'];
    if (speed is num) return '${speed.toStringAsFixed(0)} km/h';
    final address = event.attributes['address'];
    if (address is String && address.isNotEmpty) return address;
    return 'Evento registrado pelo rastreador';
  }

  IconData _eventIcon(String type) {
    if (type.contains('Overspeed')) return Icons.speed_rounded;
    if (type.contains('geofence')) return Icons.gpp_good_outlined;
    if (type.contains('ignition')) return Icons.power_settings_new_rounded;
    if (type == 'alarm') return Icons.warning_amber_rounded;
    return Icons.circle_outlined;
  }

  Color _eventColor(Event event) {
    if (event.type == 'alarm' ||
        event.type == 'deviceOverspeed' ||
        event.type == 'geofenceExit') {
      return AppConfig.accentRed;
    }
    if (event.type.startsWith('geofence')) return AppConfig.secondaryColor;
    return AppConfig.accentOrange;
  }

  @override
  Widget build(BuildContext context) {
    final current = _currentPosition;
    final canPop = Navigator.of(context).canPop();
    final tokens = AppTokens.of(context);

    return Scaffold(
      backgroundColor: tokens.background,
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: const LatLng(-23.550520, -46.633308),
              initialZoom: 12,
              minZoom: 3,
              maxZoom: 19,
              backgroundColor: _mapStyle.mapBackgroundColor,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
              onMapReady: () {
                _mapReady = true;
                if (!_fitted) _fitRoute();
              },
              onTap: (_, _) => _pause(),
            ),
            children: [
              TileLayer(
                key: ValueKey('base-${_mapStyle.name}'),
                urlTemplate: _mapStyle.tileUrl,
                subdomains: const ['a', 'b', 'c'],
                userAgentPackageName: AppConfig.applicationId,
                maxNativeZoom: 19,
                maxZoom: 19,
                retinaMode: false,
              ),
              if (_mapStyle.overlayTileUrl != null)
                TileLayer(
                  key: ValueKey('overlay-${_mapStyle.name}'),
                  urlTemplate: _mapStyle.overlayTileUrl!,
                  subdomains: const ['a', 'b', 'c'],
                  userAgentPackageName: AppConfig.applicationId,
                  maxNativeZoom: 19,
                  maxZoom: 19,
                  retinaMode: false,
                ),
              if (_route.isNotEmpty)
                AnimatedBuilder(
                  animation: _routeReveal,
                  builder: (context, _) {
                    final t =
                        AppMotion.reduced(context) ? 1.0 : _routeReveal.value;
                    final points = _visibleRoutePoints(t);
                    if (points.length < 2) return const SizedBox.shrink();
                    return PolylineLayer(
                      polylines: [
                        Polyline(
                          points: points,
                          color: AppConfig.primaryColor,
                          strokeWidth: 4,
                          borderColor: AppConfig.darkBackground,
                          borderStrokeWidth: 2,
                        ),
                      ],
                    );
                  },
                ),
              if (_route.isNotEmpty)
                MarkerLayer(
                  markers: [
                    _routeMarker(
                      _route.first,
                      Icons.play_arrow_rounded,
                      AppConfig.accentGreen,
                      'Início',
                    ),
                    if (_route.length > 1)
                      _routeMarker(
                        _route.last,
                        Icons.flag_rounded,
                        AppConfig.accentRed,
                        'Fim',
                      ),
                    if (current != null)
                      Marker(
                        point: LatLng(current.latitude, current.longitude),
                        width: 84,
                        height: 84,
                        child: _replayMarker(current),
                      ),
                  ],
                ),
            ],
          ),
          Positioned.fill(child: _buildSheet(current)),
          _buildTopBar(canPop),
        ],
      ),
    );
  }

  Marker _routeMarker(
    Position position,
    IconData icon,
    Color color,
    String label,
  ) {
    final tokens = AppTokens.of(context);
    return Marker(
      point: LatLng(position.latitude, position.longitude),
      width: 58,
      height: 42,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: AppConfig.darkBackground, width: 2),
            ),
            child: Icon(icon, size: 13, color: Colors.black),
          ),
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            decoration: BoxDecoration(
              color: AppConfig.darkBackground.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontFamily: AppType.sans,
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: tokens.text,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _replayMarkerKey(Device device, Position position, Color color) {
    final bucket = position.isMoving ? (position.course / 15).round() % 24 : 0;
    return '${device.id}|${vehicleAssetFor(device)}|${color.toARGB32()}|'
        '${position.isMoving ? 1 : 0}|$bucket';
  }

  void _ensureReplayMarkerImage({
    required String key,
    required Device device,
    required Position position,
    required Color color,
    required Color background,
  }) {
    if (_replayMarkerImages.containsKey(key) ||
        _replayMarkerPending.contains(key)) {
      return;
    }
    _replayMarkerPending.add(key);
    unawaited(() async {
      try {
        final render = await renderVehicleMarker(
          device: device,
          color: color,
          background: background,
          selected: true,
          moving: position.isMoving,
          course: position.course,
        );
        if (!mounted) return;
        setState(() => _replayMarkerImages[key] = render.bytes);
      } catch (_) {
        // O avatar padrão continua visível até o próximo frame.
      } finally {
        _replayMarkerPending.remove(key);
      }
    }());
  }

  Widget _replayMarker(Position position) {
    final device = _selectedDevice;
    final tokens = AppTokens.of(context);
    if (device == null) {
      return _fallbackReplayMarker(position, tokens);
    }
    final moving = position.isMoving;
    final color = moving ? tokens.moving : tokens.brand;
    final key = _replayMarkerKey(device, position, color);
    final bytes = _replayMarkerImages[key];
    if (bytes == null) {
      _ensureReplayMarkerImage(
        key: key,
        device: device,
        position: position,
        color: color,
        background: tokens.raised,
      );
      return VehicleAvatar(device: device, position: position, size: 62);
    }
    return Image.memory(
      bytes,
      width: 84,
      height: 84,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
    );
  }

  Widget _fallbackReplayMarker(Position position, AppTokens tokens) {
    return Center(
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: tokens.brandFill,
          shape: BoxShape.circle,
          border: Border.all(color: tokens.background, width: 2),
          boxShadow: [
            BoxShadow(
              color: tokens.brandDeep.withValues(alpha: 0.25),
              blurRadius: 14,
            ),
          ],
        ),
        child: Transform.rotate(
          angle: position.course * math.pi / 180,
          child: Icon(
            Icons.navigation_rounded,
            size: 18,
            color: tokens.onBrand,
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(bool canPop) {
    final tokens = AppTokens.of(context);
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.sm,
            AppSpace.xs,
            AppSpace.sm,
            0,
          ),
          child: Column(
            children: [
              AppGlass(
                padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
                radius: AppRadius.lg,
                child: Row(
                  children: [
                    if (canPop)
                      AppBackButton(filled: false)
                    else
                      const SizedBox(width: AppSpace.xs),
                    const SizedBox(width: 2),
                    Expanded(
                      child: Text(
                        'Trajeto',
                        style: TextStyle(
                          fontFamily: AppType.serif,
                          fontSize: 22,
                          height: 1.1,
                          color: tokens.text,
                        ),
                      ),
                    ),
                    AppIconButton(
                      icon: Icons.layers_outlined,
                      iconSize: 19,
                      tooltip: 'Mapa · ${_mapStyle.label}',
                      onPressed: _pickMapStyle,
                    ),
                    AppIconButton(
                      icon: Icons.center_focus_strong_rounded,
                      iconSize: 19,
                      tooltip: 'Enquadrar rota',
                      onPressed: _fitRoute,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.xs),
              Row(
                children: [
                  Expanded(
                    child: _selectorChip(
                      icon: Icons.directions_car_outlined,
                      label: _selectedDevice?.plateOrFallback ?? 'Veículo',
                      onTap: _pickDevice,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _selectorChip(
                      icon: Icons.date_range_outlined,
                      label: _periodLabel,
                      onTap: _pickPeriod,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _selectorChip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final tokens = AppTokens.of(context);
    return AppPressable(
      onTap: onTap,
      haptic: false,
      scale: 0.98,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.sm,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: tokens.overlay,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: tokens.hairline),
        ),
        child: Row(
          children: [
            Icon(icon, size: 14, color: tokens.brand),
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
            Icon(
              Icons.unfold_more_rounded,
              size: 14,
              color: tokens.textTertiary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSheet(Position? current) {
    return DraggableScrollableSheet(
      initialChildSize: 0.55,
      minChildSize: 0.24,
      maxChildSize: 0.9,
      snap: true,
      snapSizes: const [0.24, 0.55, 0.9],
      builder: (context, scrollController) {
        final tokens = AppTokens.of(context);
        return Container(
          decoration: BoxDecoration(
            color: tokens.raised,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppRadius.xl),
            ),
            border: Border(top: BorderSide(color: tokens.hairline)),
          ),
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(
              AppSpace.lg,
              AppSpace.sm,
              AppSpace.lg,
              AppSpace.xl,
            ),
            children: [
              const AppSheetHandle(),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                )
              else if (_error != null)
                EmptyState(
                  icon: Icons.route_outlined,
                  title: 'Trajeto indisponível',
                  message: _error!,
                  actionLabel: 'Tentar novamente',
                  onAction: _loadRoute,
                  isError: true,
                )
              else if (_route.isEmpty)
                EmptyState(
                  icon: Icons.route_outlined,
                  title: 'Nenhum trajeto no período',
                  message:
                      'O veículo ${_selectedDevice?.name ?? ''} não registrou posições no período selecionado.',
                  actionLabel: 'Escolher período',
                  onAction: _pickPeriod,
                )
              else ...[
                _buildPlayer(current),
                const SizedBox(height: AppSpace.sm),
                _buildSpeedGraph(),
                const SizedBox(height: AppSpace.md),
                _buildSummary(),
                const SizedBox(height: 16),
                const SectionHeader(title: 'Paradas e pontos de controle'),
                ..._timelineEntries.map(_buildTimelineItem),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    _mapStyle.attribution,
                    style: const TextStyle(
                      fontSize: 8,
                      color: Color(0xFF6E6E74),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildPlayer(Position? current) {
    final tokens = AppTokens.of(context);
    final time = current?.fixTime ?? _route.first.fixTime;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _selectedDevice?.name ?? 'Veículo',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${_formatRouteTime(time)} • '
                    '${current == null ? '—' : formatSpeed(current.speedKmh)}',
                    style: TextStyle(fontSize: 12, color: tokens.textSecondary),
                  ),
                ],
              ),
            ),
            Material(
              color: tokens.brandFill,
              shape: const CircleBorder(),
              child: InkWell(
                onTap: _togglePlay,
                customBorder: const CircleBorder(),
                child: SizedBox(
                  width: 50,
                  height: 50,
                  child: Icon(
                    _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: tokens.onBrand,
                    size: 26,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Slider(
          value: _progress,
          onChanged: (value) {
            setState(() => _progress = value);
            if (_playing) {
              _startTimer();
            }
          },
        ),
        Row(
          children: [
            Text(
              _formatRouteTime(_route.first.fixTime),
              style: TextStyle(fontSize: 10.5, color: tokens.textSecondary),
            ),
            const Spacer(),
            Text(
              _formatRouteTime(_route.last.fixTime),
              style: TextStyle(fontSize: 10.5, color: tokens.textSecondary),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Icon(Icons.speed_rounded, size: 14, color: tokens.textSecondary),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                'Velocidade do replay',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: tokens.textSecondary),
              ),
            ),
            ...[0.5, 1.0, 2.0, 5.0].map(
              (speed) => Padding(
                padding: const EdgeInsets.only(left: 6),
                child: GestureDetector(
                  onTap: () {
                    setState(() => _speedMultiplier = speed);
                    if (_playing) _startTimer();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color:
                          _speedMultiplier == speed
                              ? tokens.brandFill
                              : tokens.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color:
                            _speedMultiplier == speed
                                ? tokens.brandDeep
                                : tokens.hairline,
                      ),
                    ),
                    child: Text(
                      '${speed == speed.roundToDouble() ? speed.toInt() : speed}x',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color:
                            _speedMultiplier == speed
                                ? tokens.onBrand
                                : tokens.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (current?.address?.isNotEmpty == true) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                Icons.location_on_outlined,
                size: 13,
                color: tokens.textSecondary,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  current!.address!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10.5, color: tokens.textSecondary),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildSpeedGraph() {
    if (_route.length < 2) return const SizedBox.shrink();
    final tokens = AppTokens.of(context);
    final values = _route.map((position) => position.speedKmh).toList();
    final maxSpeed = values.reduce(math.max);
    return AppSurface(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.sm,
        AppSpace.sm,
        AppSpace.sm,
        AppSpace.xs,
      ),
      radius: AppRadius.md,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'Velocidade',
                style: TextStyle(
                  fontFamily: AppType.sans,
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: tokens.textSecondary,
                ),
              ),
              const Spacer(),
              Text(
                'máx. ${maxSpeed.round()} km/h',
                style: TextStyle(
                  fontFamily: AppType.mono,
                  fontSize: 10,
                  color: tokens.textTertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              void seek(double dx) {
                final value = (dx / width).clamp(0.0, 1.0);
                setState(() => _progress = value);
                if (_playing) _startTimer();
              }

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) => seek(details.localPosition.dx),
                onHorizontalDragUpdate:
                    (details) => seek(details.localPosition.dx),
                child: SizedBox(
                  height: 58,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _SpeedGraphPainter(
                      values: values,
                      progress: _progress,
                      color: tokens.brand,
                      muted: tokens.hairline,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSummary() {
    final tokens = AppTokens.of(context);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _summaryBox(
                'Distância',
                formatDistance(_analysis.distanceKm),
                tokens.brand,
                Icons.straighten_rounded,
              ),
            ),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: _summaryBox(
                'Duração',
                formatDuration(_analysis.duration),
                tokens.text,
                Icons.schedule_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.xs),
        Row(
          children: [
            Expanded(
              child: _summaryBox(
                'Parado',
                formatDuration(_analysis.stoppedDuration),
                tokens.warning,
                Icons.pause_circle_outline,
              ),
            ),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: _summaryBox(
                'Vel. máxima',
                formatSpeed(_analysis.maxSpeedKmh),
                tokens.critical,
                Icons.speed_rounded,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _summaryBox(String label, String value, Color color, IconData icon) {
    final tokens = AppTokens.of(context);
    return AppSurface(
      padding: const EdgeInsets.all(AppSpace.sm),
      radius: AppRadius.md,
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 15, color: color),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.dataSmall.copyWith(fontSize: 15, color: color),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineItem(_TimelineEntry entry) {
    final tokens = AppTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: entry.color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                  border: Border.all(color: entry.color.withValues(alpha: 0.4)),
                ),
                child: Icon(entry.icon, size: 14, color: entry.color),
              ),
              Container(width: 1, height: 22, color: tokens.hairline),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          entry.title,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        _formatRouteTime(entry.time),
                        style: TextStyle(
                          fontSize: 10.5,
                          color: tokens.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    entry.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: tokens.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpeedGraphPainter extends CustomPainter {
  _SpeedGraphPainter({
    required this.values,
    required this.progress,
    required this.color,
    required this.muted,
  });

  final List<double> values;
  final double progress;
  final Color color;
  final Color muted;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final maxValue = values.reduce(math.max);
    final safeMax = maxValue <= 0 ? 1.0 : maxValue;
    const verticalPadding = 6.0;
    final chartHeight = size.height - verticalPadding * 2;
    final dx = size.width / (values.length - 1);

    Offset pointAt(int index) {
      final x = index * dx;
      final y =
          verticalPadding +
          chartHeight -
          (values[index] / safeMax).clamp(0.0, 1.0) * chartHeight;
      return Offset(x, y);
    }

    final gridPaint =
        Paint()
          ..color = muted
          ..strokeWidth = 1;
    for (var i = 0; i < 3; i++) {
      final y = verticalPadding + chartHeight * (i / 2);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final line = Path()..moveTo(pointAt(0).dx, pointAt(0).dy);
    for (var i = 1; i < values.length; i++) {
      final point = pointAt(i);
      line.lineTo(point.dx, point.dy);
    }

    final area =
        Path.from(line)
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close();
    canvas.drawPath(area, Paint()..color = color.withValues(alpha: 0.10));
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    final playheadX = size.width * progress.clamp(0.0, 1.0);
    final playheadIndex = (progress * (values.length - 1)).round().clamp(
      0,
      values.length - 1,
    );
    final playhead = pointAt(playheadIndex);
    canvas.drawLine(
      Offset(playheadX, 0),
      Offset(playheadX, size.height),
      Paint()
        ..color = color.withValues(alpha: 0.35)
        ..strokeWidth = 1,
    );
    canvas.drawCircle(
      Offset(playheadX, playhead.dy),
      4,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _SpeedGraphPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.muted != muted;
}

class _TimelineEntry {
  const _TimelineEntry({
    required this.time,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  final DateTime time;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
}

class _DevicePickerSheet extends StatefulWidget {
  const _DevicePickerSheet({required this.devices, this.selectedDevice});

  final List<Device> devices;
  final Device? selectedDevice;

  @override
  State<_DevicePickerSheet> createState() => _DevicePickerSheetState();
}

class _DevicePickerSheetState extends State<_DevicePickerSheet> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Device> get _filteredDevices {
    final query = _query.trim().toLowerCase();
    final devices =
        widget.devices.where((device) {
            if (query.isEmpty) return true;
            return device.name.toLowerCase().contains(query) ||
                device.plateOrFallback.toLowerCase().contains(query) ||
                device.uniqueId.toLowerCase().contains(query);
          }).toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
    return devices;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final devices = _filteredDevices;
    final total = widget.devices.length;
    final searching = _query.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Escolher veículo',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 3),
              Text(
                searching
                    ? '${devices.length} de $total veículos encontrados'
                    : '$total veículos disponíveis',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: tokens.textSecondary),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
          child: TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _query = value),
            textInputAction: TextInputAction.search,
            autocorrect: false,
            enableSuggestions: false,
            cursorColor: tokens.brand,
            decoration: InputDecoration(
              hintText: 'Buscar por nome, placa ou IMEI',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon:
                  searching
                      ? IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        tooltip: 'Limpar busca',
                        icon: const Icon(Icons.close_rounded, size: 18),
                      )
                      : null,
            ),
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        Expanded(
          child:
              devices.isEmpty
                  ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpace.xl),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.search_off_rounded,
                            size: 34,
                            color: tokens.textTertiary,
                          ),
                          const SizedBox(height: AppSpace.sm),
                          Text(
                            'Nenhum veículo encontrado',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Tente buscar por outro nome, placa ou IMEI.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: tokens.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  )
                  : ListView.separated(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.only(
                      bottom:
                          AppSpace.lg + MediaQuery.paddingOf(context).bottom,
                    ),
                    itemCount: devices.length,
                    separatorBuilder:
                        (context, index) => Divider(
                          height: 1,
                          color: tokens.hairline,
                          indent: 72,
                        ),
                    itemBuilder: (context, index) {
                      final device = devices[index];
                      final selected = widget.selectedDevice?.id == device.id;
                      final online = device.status == 'online';
                      final statusLabel =
                          online
                              ? 'Online'
                              : device.status == 'offline'
                              ? 'Offline'
                              : 'Sem sinal';
                      return AppPressable(
                        onTap: () => Navigator.pop(context, device),
                        haptic: false,
                        child: Container(
                          color:
                              selected ? tokens.brandSoft : Colors.transparent,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpace.lg,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              VehicleAvatar(device: device, size: 40),
                              const SizedBox(width: AppSpace.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      device.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          Theme.of(
                                            context,
                                          ).textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${device.plateOrFallback} · '
                                      '$statusLabel',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall?.copyWith(
                                        color: tokens.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (selected)
                                Icon(
                                  Icons.check_circle_rounded,
                                  size: 20,
                                  color: tokens.brand,
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
        ),
      ],
    );
  }
}

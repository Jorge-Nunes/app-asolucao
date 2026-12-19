import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:traccar_manager/config/app_config.dart';
import 'package:traccar_manager/core/map/map_style.dart';
import 'package:traccar_manager/core/models/anchor_geofence.dart';
import 'package:traccar_manager/core/models/device.dart';
import 'package:traccar_manager/core/models/position.dart';
import 'package:traccar_manager/core/services/app_navigation_controller.dart';
import 'package:traccar_manager/core/services/street_view_service.dart';
import 'package:traccar_manager/core/services/traccar_api_service.dart';
import 'package:traccar_manager/core/services/traccar_socket_service.dart';
import 'package:traccar_manager/core/utils/fleet_stats.dart';
import 'package:traccar_manager/core/utils/formatters.dart';
import 'package:traccar_manager/core/motion/app_motion.dart';
import 'package:traccar_manager/core/routes/app_page_route.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/app_type.dart';
import 'package:traccar_manager/core/utils/map_fit.dart';
import 'package:traccar_manager/core/widgets/app_buttons.dart';
import 'package:traccar_manager/core/widgets/app_chrome.dart';
import 'package:traccar_manager/core/widgets/app_pressable.dart';
import 'package:traccar_manager/core/widgets/app_ui.dart';
import 'package:traccar_manager/core/widgets/map_layer_sheet.dart';
import 'package:traccar_manager/features/history/route_replay_screen.dart';
import 'package:traccar_manager/features/map/street_view_card.dart';
import 'package:traccar_manager/features/map/vehicle_card.dart';
import 'package:traccar_manager/features/map/vehicle_marker_icon.dart';
import 'package:traccar_manager/features/vehicles/vehicle_detail_screen.dart';

class LiveMapScreen extends StatefulWidget {
  const LiveMapScreen({super.key});

  @override
  State<LiveMapScreen> createState() => _LiveMapScreenState();
}

Device? _findDevice(List<Device> devices, int? id) {
  if (id == null) return null;
  for (final device in devices) {
    if (device.id == id) return device;
  }
  return null;
}

class _LiveMapScreenState extends State<LiveMapScreen> {
  final _api = TraccarApiService();
  final _socket = TraccarSocketService();
  final _streetViewService = StreetViewService();
  GoogleMapController? _mapController;

  List<Device> _devices = [];
  Map<int, Position> _positions = {};
  Map<int, AnchorGeofence> _anchors = {};
  final Set<int> _legacyAnchorMigrations = {};
  Device? _selected;
  bool _vehicleCardExpanded = false;
  bool _loading = true;
  bool _mapReady = false;
  bool _fitted = false;
  String? _error;
  String _filter = 'all';
  FleetMapStyle _mapStyle = FleetMapStyle.dark;
  bool _mapStyleChosen = false;
  Brightness? _mapBrightness;
  bool _trafficEnabled = false;
  bool _buildingsEnabled = true;
  bool _followSelected = false;
  bool _trailVisible = false;
  List<Position> _trail = [];
  int? _trailDeviceId;
  static const int _trailMaxPoints = 200;
  static const double _trailMaxMeters = 1200;
  DateTime? _suppressCameraMoveStartedUntil;
  LatLng? _cameraTarget;
  bool _gestureCameraActive = false;
  double _cameraZoom = 12.2;
  SocketStatus _socketStatus = SocketStatus.disconnected;
  int _lastFocusRequest = 0;
  int _lastRefreshRequest = 0;
  int? _pendingFocusDeviceId;
  LatLng? _pendingFocusLatLng;
  DateTime? _pendingFocusAt;
  LatLng? _alertFocusPosition;
  DateTime? _alertFocusAt;
  bool _focusLoadInProgress = false;

  final Map<String, BitmapDescriptor> _markerIcons = {};
  final Set<String> _markerIconsPending = {};

  bool _streetViewActive = false;
  bool _streetViewLoading = false;
  bool _streetViewUnavailable = false;
  bool _streetViewFetching = false;
  bool _streetViewFetchQueued = false;
  Uint8List? _streetViewImage;
  StreetViewPano? _streetViewPano;
  String? _streetViewError;
  double _streetViewHeading = 0;
  double _streetViewHeadingOffset = 0;
  double _streetViewPitch = 0;
  double _streetViewFov = 80;
  double _lastStreetViewCourse = 0;
  double _lastStreetViewHeading = 0;
  double _lastStreetViewPitch = 0;
  double _lastStreetViewFov = 80;
  DateTime? _streetViewLastFetch;
  double? _lastStreetViewLatitude;
  double? _lastStreetViewLongitude;
  Timer? _streetViewTimer;
  Timer? _streetViewLookTimer;
  int _streetViewRequestId = 0;

  StreamSubscription<List<Position>>? _positionsSubscription;
  StreamSubscription<List<Device>>? _devicesSubscription;

  @override
  void initState() {
    super.initState();
    _socketStatus = _socket.status.value;
    _lastFocusRequest = AppNavigationController.instance.focusRequest;
    _lastRefreshRequest = AppNavigationController.instance.refreshRequest;
    _socket.status.addListener(_onSocketStatusChanged);
    AppNavigationController.instance.addListener(_onFocusRequested);
    _positionsSubscription = _socket.positionsStream.listen(_onPositions);
    _devicesSubscription = _socket.devicesStream.listen(_onDevices);
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final brightness = Theme.of(context).brightness;
    if (_mapBrightness == brightness) return;
    _mapBrightness = brightness;
    if (!_mapStyleChosen) {
      _mapStyle =
          brightness == Brightness.light
              ? FleetMapStyle.light
              : FleetMapStyle.dark;
    }
  }

  @override
  void dispose() {
    _socket.status.removeListener(_onSocketStatusChanged);
    AppNavigationController.instance.removeListener(_onFocusRequested);
    _positionsSubscription?.cancel();
    _devicesSubscription?.cancel();
    _streetViewTimer?.cancel();
    _streetViewLookTimer?.cancel();
    _streetViewService.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  void _onSocketStatusChanged() {
    if (!mounted) return;
    setState(() => _socketStatus = _socket.status.value);
  }

  void _onFocusRequested() {
    final controller = AppNavigationController.instance;
    if (controller.refreshRequest != _lastRefreshRequest) {
      _lastRefreshRequest = controller.refreshRequest;
      unawaited(_loadAnchors());
    }
    if (controller.focusRequest == _lastFocusRequest) return;
    _lastFocusRequest = controller.focusRequest;
    _pendingFocusDeviceId = controller.focusDeviceId;
    final latitude = controller.focusLatitude;
    final longitude = controller.focusLongitude;
    _pendingFocusLatLng =
        latitude != null && longitude != null
            ? LatLng(latitude, longitude)
            : null;
    _pendingFocusAt = controller.focusEventTime;
    unawaited(_loadAnchors());
    unawaited(_applyPendingFocus());
  }

  Future<void> _applyPendingFocus({bool retried = false}) async {
    final id = _pendingFocusDeviceId;
    if (id == null || !mounted) return;

    final device = _findDevice(_devices, id);
    if (device == null) {
      if (retried || _focusLoadInProgress) {
        _pendingFocusDeviceId = null;
        return;
      }
      _focusLoadInProgress = true;
      await _load(showSpinner: false);
      _focusLoadInProgress = false;
      if (mounted) await _applyPendingFocus(retried: true);
      return;
    }

    final wasStreetView = _streetViewActive;
    final alertTarget = _pendingFocusLatLng;
    final alertAt = _pendingFocusAt;
    final position = _positions[id];
    setState(() {
      _selected = device;
      _vehicleCardExpanded = _shouldOpenCardExpanded;
      _filter = 'all';
      _followSelected = alertTarget == null;
      _alertFocusPosition = alertTarget;
      _alertFocusAt = alertTarget == null ? null : alertAt;
      if (_trailVisible) {
        _trailDeviceId = device.id;
        _trail = position == null ? [] : [position];
      }
      if (wasStreetView) _resetStreetViewState();
    });
    if (alertTarget != null) {
      if (_mapReady) _focusMapOn(alertTarget, zoom: 16);
      _showAlertFocusMessage(alertAt);
    } else if (position != null && _mapReady) {
      _focusCameraOn(position, zoom: 16);
    }
    if (wasStreetView) {
      unawaited(_fetchStreetView(force: true));
    }
    _pendingFocusDeviceId = null;
    _pendingFocusLatLng = null;
    _pendingFocusAt = null;
  }

  void _showAlertFocusMessage(DateTime? at) {
    if (!mounted) return;
    final time = at == null ? '' : ' de ${formatTime(at)}';
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Mostrando a posição do alerta$time. '
          'Toque em Seguir para voltar ao veículo.',
        ),
        action: SnackBarAction(label: 'Seguir', onPressed: _toggleFollow),
        duration: const Duration(seconds: 6),
      ),
    );
  }

  void _onPositions(List<Position> positions) {
    if (!mounted || positions.isEmpty) return;
    Position? followed;
    setState(() {
      for (final position in positions) {
        if (position.latitude == 0 && position.longitude == 0) continue;
        _positions[position.deviceId] = position;
        if (position.deviceId == _selected?.id) {
          _appendTrailPoint(position);
          followed = position;
        }
      }
    });
    if (followed != null) {
      if (_followSelected) _followCamera(followed!);
      if (_streetViewActive) _syncStreetViewWithSelected();
    }
  }

  void _appendTrailPoint(Position position) {
    if (!_trailVisible || _trailDeviceId != position.deviceId) return;
    final last = _trail.isEmpty ? null : _trail.last;
    if (last != null) {
      if (position.id == last.id && position.fixTime == last.fixTime) return;
      if (position.fixTime.isBefore(last.fixTime)) return;
      if (position.speedKmh < 3 &&
          _distanceMeters(
                last.latitude,
                last.longitude,
                position.latitude,
                position.longitude,
              ) <
              6) {
        return;
      }
    }
    _trail.add(position);
    while (_trail.length > _trailMaxPoints) {
      _trail.removeAt(0);
    }
    while (_trail.length > 1) {
      final first = _trail.first;
      final current = _trail.last;
      if (_distanceMeters(
            first.latitude,
            first.longitude,
            current.latitude,
            current.longitude,
          ) <=
          _trailMaxMeters) {
        break;
      }
      _trail.removeAt(0);
    }
  }

  void _followCamera(Position position) {
    if (!_mapReady || !_followSelected) return;
    _suppressCameraMoveStartedUntil = DateTime.now().add(
      const Duration(milliseconds: 900),
    );
    _mapController?.animateCamera(
      CameraUpdate.newLatLng(LatLng(position.latitude, position.longitude)),
      duration: const Duration(milliseconds: 700),
    );
  }

  void _focusCameraOn(Position position, {double? zoom}) {
    if (!_mapReady) return;
    _suppressCameraMoveStartedUntil = DateTime.now().add(
      const Duration(milliseconds: 800),
    );
    _mapController?.animateCamera(
      CameraUpdate.newLatLngZoom(
        LatLng(position.latitude, position.longitude),
        (zoom ?? _cameraZoom).clamp(15.0, 18.0),
      ),
      duration: const Duration(milliseconds: 520),
    );
  }

  void _focusMapOn(LatLng target, {double zoom = 16}) {
    if (!_mapReady) return;
    _suppressCameraMoveStartedUntil = DateTime.now().add(
      const Duration(milliseconds: 800),
    );
    _mapController?.animateCamera(
      CameraUpdate.newLatLngZoom(target, zoom),
      duration: const Duration(milliseconds: 520),
    );
  }

  void _toggleFollow() {
    final device = _selected;
    if (device == null) {
      _fitAll();
      return;
    }
    AppHaptics.select();
    final next = !_followSelected;
    setState(() {
      _followSelected = next;
      if (next) {
        _alertFocusPosition = null;
        _alertFocusAt = null;
      }
    });
    if (next) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      final position = _positions[device.id];
      if (position != null) {
        _focusCameraOn(position, zoom: math.max(_cameraZoom, 15.5));
      }
    }
  }

  void _toggleTrail() {
    final device = _selected;
    if (device == null) return;
    AppHaptics.select();
    if (_trailVisible) {
      setState(() {
        _trailVisible = false;
        _trail = [];
        _trailDeviceId = null;
      });
      return;
    }
    final position = _positions[device.id];
    setState(() {
      _trailVisible = true;
      _trailDeviceId = device.id;
      _trail = position == null ? [] : [position];
    });
  }

  void _onCameraMoveStarted() {
    final suppressUntil = _suppressCameraMoveStartedUntil;
    if (suppressUntil != null && DateTime.now().isBefore(suppressUntil)) {
      return;
    }
    _gestureCameraActive = true;
  }

  void _onCameraIdle() {
    if (!_gestureCameraActive) return;
    _gestureCameraActive = false;
    if (!_followSelected) return;
    final selected = _selected;
    final target = _cameraTarget;
    final position = selected == null ? null : _positions[selected.id];
    if (position == null || target == null) return;
    final distance = _distanceMeters(
      target.latitude,
      target.longitude,
      position.latitude,
      position.longitude,
    );
    if (distance > 60) {
      setState(() => _followSelected = false);
    }
  }

  void _onDevices(List<Device> devices) {
    if (!mounted || devices.isEmpty) return;
    setState(() {
      final byId = {for (final device in _devices) device.id: device};
      for (final device in devices) {
        byId[device.id] = device;
      }
      _devices = byId.values.toList();
      final selectedId = _selected?.id;
      _selected = _findDevice(_devices, selectedId) ?? _selected;
    });
    if (_streetViewActive) {
      if (_selected == null) {
        _closeStreetView();
      } else {
        _syncStreetViewWithSelected();
      }
    }
  }

  Future<List<Map<String, dynamic>>?> _loadGeofencesSafe() async {
    try {
      return await _api.getGeofences();
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadAnchors() async {
    final geofences = await _loadGeofencesSafe();
    if (!mounted || geofences == null) return;
    _applyGeofences(geofences);
  }

  void _applyGeofences(List<Map<String, dynamic>> geofences) {
    if (!mounted) return;
    final anchors = <int, AnchorGeofence>{};
    for (final json in geofences) {
      final anchor = AnchorGeofence.fromJson(json);
      if (anchor == null) continue;
      anchors[anchor.deviceId] = anchor;
      _migrateLegacyAnchor(json, anchor);
    }
    setState(() => _anchors = anchors);
  }

  /// Versões antigas criavam a cerca com `isAnchor`, que a Tarkan usa para
  /// escondê-la da lista de Geocercas. Converte para o marcador próprio do app
  /// sem tocar em âncoras nativas criadas pelo próprio Tarkan.
  void _migrateLegacyAnchor(Map<String, dynamic> json, AnchorGeofence anchor) {
    if (!AnchorGeofence.isLegacy(json)) return;
    if (!_legacyAnchorMigrations.add(anchor.id)) return;
    unawaited(() async {
      try {
        await _api.updateGeofence(
          anchor.id,
          AnchorGeofence.visiblePayload(json),
        );
      } catch (_) {
        _legacyAnchorMigrations.remove(anchor.id);
      }
    }());
  }

  Future<void> _load({bool showSpinner = true}) async {
    if (showSpinner && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    } else if (mounted) {
      setState(() => _error = null);
    }

    try {
      final geofencesFuture = _loadGeofencesSafe();
      final results = await Future.wait([
        _api.getDevices(),
        _api.getPositions(),
      ]);
      final devices = results[0] as List<Device>;
      final positions =
          (results[1] as List<Position>)
              .where(
                (position) => position.latitude != 0 || position.longitude != 0,
              )
              .toList();

      if (!mounted) return;
      setState(() {
        _devices = devices;
        _positions = {
          for (final position in positions) position.deviceId: position,
        };
        final selectedId = _selected?.id;
        _selected = _findDevice(devices, selectedId);
        if (_selected == null) {
          _followSelected = false;
          _vehicleCardExpanded = false;
          _alertFocusPosition = null;
          _alertFocusAt = null;
          _trail = [];
          _trailDeviceId = null;
        }
        _loading = false;
        _error = null;
      });
      if (_streetViewActive) {
        if (_selected == null) {
          _closeStreetView();
        } else {
          _syncStreetViewWithSelected();
        }
      }
      final geofences = await geofencesFuture;
      if (!mounted) return;
      if (geofences != null) _applyGeofences(geofences);
      if (!_fitted && _selected == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _fitAll());
      } else if (!_fitted && _selected != null) {
        final selectedPosition = _positions[_selected!.id];
        if (selectedPosition != null) {
          _fitted = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              _focusCameraOn(
                selectedPosition,
                zoom: math.max(_cameraZoom, 15.5),
              );
            }
          });
        }
      }
      if (_pendingFocusDeviceId != null) {
        unawaited(_applyPendingFocus());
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
        _error = 'Não foi possível carregar a frota: $error';
      });
    }
  }

  void _fitAll() {
    if (!_mapReady) return;
    if (_alertFocusPosition != null) {
      setState(() {
        _alertFocusPosition = null;
        _alertFocusAt = null;
      });
    }
    final points = <ll.LatLng>[
      ..._devices
          .map((device) => _positions[device.id])
          .whereType<Position>()
          .map((position) => ll.LatLng(position.latitude, position.longitude)),
      ..._anchors.values.map(
        (anchor) => ll.LatLng(anchor.center.latitude, anchor.center.longitude),
      ),
    ];
    if (points.isEmpty) return;
    final fit = fitCoordinates(points, maxZoom: 14.5);
    _mapController?.animateCamera(
      CameraUpdate.newLatLngZoom(
        LatLng(fit.center.latitude, fit.center.longitude),
        fit.zoom,
      ),
      duration: const Duration(milliseconds: 480),
    );
    _fitted = true;
  }

  void _zoomBy(double delta) {
    if (!_mapReady) return;
    _mapController?.animateCamera(CameraUpdate.zoomBy(delta));
  }

  List<Device> get _filteredDevices {
    return _devices.where((device) {
      final position = _positions[device.id];
      switch (_filter) {
        case 'moving':
          return FleetStats.isMoving(device, position);
        case 'stopped':
          return FleetStats.isStopped(device, position);
        case 'offline':
          return !FleetStats.isOnline(device);
        default:
          return true;
      }
    }).toList();
  }

  int get _onlineCount => _devices.where(FleetStats.isOnline).length;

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

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
    _mapReady = true;
    if (!_fitted && _selected == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _fitAll();
      });
    }
    if (_pendingFocusDeviceId != null) {
      unawaited(_applyPendingFocus());
    } else if (_alertFocusPosition != null) {
      _focusMapOn(_alertFocusPosition!, zoom: 16);
    } else if (_selected != null) {
      final position = _positions[_selected!.id];
      if (position != null) {
        _focusCameraOn(position, zoom: math.max(_cameraZoom, 15.5));
      }
    }
  }

  void _selectDevice(Device device) {
    AppHaptics.select();
    final position = _positions[device.id];
    final streetViewWasActive = _streetViewActive;
    final changed = _selected?.id != device.id;
    setState(() {
      _selected = device;
      _vehicleCardExpanded = _shouldOpenCardExpanded;
      _followSelected = true;
      _alertFocusPosition = null;
      _alertFocusAt = null;
      if (_trailVisible && changed) {
        _trailDeviceId = device.id;
        _trail = position == null ? [] : [position];
      }
      if (streetViewWasActive) _resetStreetViewState();
    });
    if (position != null) {
      _focusCameraOn(position, zoom: math.max(_cameraZoom, 15.5));
    }
    if (streetViewWasActive) {
      unawaited(_fetchStreetView(force: true));
    }
  }

  void _clearSelection() {
    _streetViewTimer?.cancel();
    _streetViewLookTimer?.cancel();
    _streetViewRequestId++;
    if (_selected == null && !_streetViewActive) return;
    setState(() {
      _selected = null;
      _vehicleCardExpanded = false;
      _followSelected = false;
      _alertFocusPosition = null;
      _alertFocusAt = null;
      _trail = [];
      _trailDeviceId = null;
      _streetViewActive = false;
      _streetViewLoading = false;
      _streetViewFetchQueued = false;
      _streetViewImage = null;
      _streetViewPano = null;
      _streetViewError = null;
      _streetViewUnavailable = false;
    });
  }

  void _toggleVehicleCard({bool? expanded}) {
    if (MediaQuery.sizeOf(context).height < 700) return;
    final next = expanded ?? !_vehicleCardExpanded;
    if (next == _vehicleCardExpanded) return;
    AppHaptics.select();
    setState(() => _vehicleCardExpanded = next);
  }

  void _focusSelectedVehicle() {
    final device = _selected;
    if (device == null) return;
    final position = _positions[device.id];
    if (position == null) return;
    AppHaptics.tap();
    _focusCameraOn(position, zoom: math.max(_cameraZoom, 15.5));
  }

  void _openAlerts(Device device) {
    AppHaptics.tap();
    AppNavigationController.instance.openAlerts(deviceId: device.id);
  }

  Device? _preferredStreetViewDevice() {
    for (final device in _devices) {
      if (_positions[device.id]?.isMoving == true) return device;
    }
    for (final device in _devices) {
      if (device.status == 'online' && _positions[device.id] != null) {
        return device;
      }
    }
    for (final device in _devices) {
      if (_positions[device.id] != null) return device;
    }
    return _devices.isEmpty ? null : _devices.first;
  }

  void _toggleStreetView() {
    if (_streetViewActive) {
      _closeStreetView();
      return;
    }
    final device = _selected ?? _preferredStreetViewDevice();
    if (device == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nenhum veículo disponível para abrir o Street View.'),
        ),
      );
      return;
    }
    AppHaptics.tap();
    final position = _positions[device.id];
    final changed = _selected?.id != device.id;
    setState(() {
      _selected = device;
      _vehicleCardExpanded = false;
      _followSelected = true;
      _alertFocusPosition = null;
      _alertFocusAt = null;
      _streetViewActive = true;
      if (_trailVisible && changed) {
        _trailDeviceId = device.id;
        _trail = position == null ? [] : [position];
      }
      _resetStreetViewState();
    });
    if (position != null) {
      _focusCameraOn(position, zoom: 16);
    }
    unawaited(_fetchStreetView(force: true));
  }

  void _closeStreetView() {
    _streetViewTimer?.cancel();
    _streetViewLookTimer?.cancel();
    _streetViewRequestId++;
    if (!mounted) {
      _streetViewActive = false;
      return;
    }
    setState(() {
      _streetViewActive = false;
      _streetViewLoading = false;
      _streetViewFetchQueued = false;
      _streetViewImage = null;
      _streetViewPano = null;
      _streetViewError = null;
      _streetViewUnavailable = false;
    });
  }

  void _resetStreetViewState() {
    _streetViewTimer?.cancel();
    _streetViewLookTimer?.cancel();
    _streetViewRequestId++;
    _streetViewLoading = true;
    _streetViewUnavailable = false;
    _streetViewFetchQueued = false;
    _streetViewImage = null;
    _streetViewPano = null;
    _streetViewError = null;
    _streetViewHeadingOffset = 0;
    _streetViewPitch = 0;
    _streetViewFov = 80;
    _lastStreetViewPitch = 0;
    _lastStreetViewFov = 80;
    _streetViewLastFetch = null;
    _lastStreetViewLatitude = null;
    _lastStreetViewLongitude = null;
    final position = _selected == null ? null : _positions[_selected!.id];
    if (position != null && position.isMoving) {
      _lastStreetViewCourse = position.course;
    }
    _streetViewHeading = _streetViewHeadingFor(position);
    _lastStreetViewHeading = _streetViewHeading;
    if (position == null) {
      _streetViewLoading = false;
      _streetViewError = 'Aguardando a próxima posição do veículo.';
    }
  }

  double get _streetViewBaseCourse {
    final position = _selected == null ? null : _positions[_selected!.id];
    return position != null && position.isMoving
        ? position.course
        : _lastStreetViewCourse;
  }

  double _streetViewHeadingFor(Position? position) {
    final course =
        position != null && position.isMoving
            ? position.course
            : _lastStreetViewCourse;
    return (course + _streetViewHeadingOffset) % 360;
  }

  void _syncStreetViewWithSelected() {
    if (!_streetViewActive) return;
    final position = _selected == null ? null : _positions[_selected!.id];
    if (position == null) {
      if (_streetViewImage == null && !_streetViewLoading) {
        setState(() {
          _streetViewLoading = false;
          _streetViewError = 'Aguardando a próxima posição do veículo.';
        });
      }
      return;
    }
    if (position.isMoving) _lastStreetViewCourse = position.course;
    _streetViewHeading = _streetViewHeadingFor(position);
    unawaited(_fetchStreetView());
  }

  Future<void> _fetchStreetView({bool force = false}) async {
    if (!mounted || !_streetViewActive) return;
    final device = _selected;
    if (device == null) return;
    final position = _positions[device.id];
    if (position == null) {
      setState(() {
        _streetViewLoading = false;
        _streetViewError = 'Aguardando a próxima posição do veículo.';
      });
      return;
    }

    if (position.isMoving) _lastStreetViewCourse = position.course;
    final heading = _streetViewHeadingFor(position);
    final pitch = _streetViewPitch.clamp(-35.0, 35.0);
    final fov = _streetViewFov.clamp(50.0, 100.0);
    _streetViewHeading = heading;
    final moved =
        _lastStreetViewLatitude == null || _lastStreetViewLongitude == null
            ? double.infinity
            : _distanceMeters(
              _lastStreetViewLatitude!,
              _lastStreetViewLongitude!,
              position.latitude,
              position.longitude,
            );
    final headingDelta = _angleDelta(heading, _lastStreetViewHeading);
    final pitchDelta = (pitch - _lastStreetViewPitch).abs();
    final fovDelta = (fov - _lastStreetViewFov).abs();
    final changed =
        force ||
        _streetViewPano == null ||
        _streetViewUnavailable ||
        moved >= 14 ||
        headingDelta >= 16 ||
        pitchDelta >= 1.5 ||
        fovDelta >= 1.5;
    if (!changed) return;

    final lastFetch = _streetViewLastFetch;
    if (!force && lastFetch != null) {
      final elapsed = DateTime.now().difference(lastFetch);
      const minimumGap = Duration(milliseconds: 2200);
      if (elapsed < minimumGap) {
        if (_streetViewTimer?.isActive != true) {
          _streetViewTimer = Timer(minimumGap - elapsed, () {
            if (mounted) unawaited(_fetchStreetView(force: true));
          });
        }
        return;
      }
    }

    _streetViewTimer?.cancel();
    if (_streetViewFetching) {
      if (force) _streetViewFetchQueued = true;
      return;
    }
    _streetViewFetching = true;
    _streetViewFetchQueued = false;
    final requestId = ++_streetViewRequestId;
    final deviceId = device.id;
    setState(() {
      _streetViewLoading = true;
      if (_streetViewImage == null) {
        _streetViewError = null;
        _streetViewUnavailable = false;
      }
    });

    try {
      final reusePano =
          _streetViewPano != null && !_streetViewUnavailable && moved < 22;
      final pano =
          reusePano
              ? _streetViewPano
              : await _streetViewService.fetchPano(
                latitude: position.latitude,
                longitude: position.longitude,
              );
      if (!_streetViewRequestIsCurrent(requestId, deviceId)) return;
      if (pano == null) {
        _streetViewLastFetch = DateTime.now();
        _lastStreetViewLatitude = position.latitude;
        _lastStreetViewLongitude = position.longitude;
        _lastStreetViewHeading = heading;
        _lastStreetViewPitch = pitch;
        _lastStreetViewFov = fov;
        setState(() {
          _streetViewLoading = false;
          _streetViewUnavailable = true;
          _streetViewError = null;
          _streetViewPano = null;
          _streetViewImage = null;
        });
        return;
      }

      final bytes = await _streetViewService.fetchImage(
        panoId: pano.panoId,
        heading: heading,
        pitch: pitch,
        fov: fov,
      );
      if (!_streetViewRequestIsCurrent(requestId, deviceId)) return;
      _streetViewLastFetch = DateTime.now();
      _lastStreetViewLatitude = position.latitude;
      _lastStreetViewLongitude = position.longitude;
      _lastStreetViewHeading = heading;
      _lastStreetViewPitch = pitch;
      _lastStreetViewFov = fov;
      setState(() {
        _streetViewPano = pano;
        _streetViewImage = bytes;
        _streetViewLoading = false;
        _streetViewUnavailable = false;
        _streetViewError = null;
      });
    } on StreetViewException catch (error) {
      _handleStreetViewFailure(
        requestId,
        deviceId,
        error.message,
        position,
        pitch,
        fov,
      );
    } catch (_) {
      _handleStreetViewFailure(
        requestId,
        deviceId,
        'Sem conexão com o Street View.',
        position,
        pitch,
        fov,
      );
    } finally {
      _streetViewFetching = false;
      if (_streetViewFetchQueued && mounted && _streetViewActive) {
        _streetViewFetchQueued = false;
        unawaited(_fetchStreetView(force: true));
      }
    }
  }

  bool _streetViewRequestIsCurrent(int requestId, int deviceId) =>
      mounted &&
      requestId == _streetViewRequestId &&
      _streetViewActive &&
      _selected?.id == deviceId;

  void _handleStreetViewFailure(
    int requestId,
    int deviceId,
    String message,
    Position position,
    double pitch,
    double fov,
  ) {
    if (!_streetViewRequestIsCurrent(requestId, deviceId)) return;
    _streetViewLastFetch = DateTime.now();
    _lastStreetViewLatitude = position.latitude;
    _lastStreetViewLongitude = position.longitude;
    _lastStreetViewPitch = pitch;
    _lastStreetViewFov = fov;
    setState(() {
      _streetViewLoading = false;
      _streetViewError = message;
      _streetViewUnavailable = false;
    });
  }

  void _onStreetViewLook(double heading, double pitch, double fov) {
    _applyStreetViewLook(heading, pitch, fov);
    if (_streetViewLookTimer?.isActive != true) {
      _streetViewLookTimer = Timer(const Duration(milliseconds: 480), () {
        _streetViewLookTimer = null;
        if (mounted) unawaited(_fetchStreetView(force: true));
      });
    }
  }

  void _onStreetViewLookEnd(double heading, double pitch, double fov) {
    _applyStreetViewLook(heading, pitch, fov);
    _streetViewLookTimer?.cancel();
    _streetViewLookTimer = null;
    if (mounted) unawaited(_fetchStreetView(force: true));
  }

  void _applyStreetViewLook(double heading, double pitch, double fov) {
    final base = _streetViewBaseCourse;
    _streetViewHeadingOffset = (heading - base) % 360;
    _streetViewHeading = (base + _streetViewHeadingOffset) % 360;
    _streetViewPitch = pitch.clamp(-35.0, 35.0);
    _streetViewFov = fov.clamp(50.0, 100.0);
  }

  void _resetStreetViewLook() {
    if (_selected == null) return;
    AppHaptics.select();
    _streetViewLookTimer?.cancel();
    _streetViewLookTimer = null;
    setState(() {
      _streetViewHeadingOffset = 0;
      _streetViewPitch = 0;
      _streetViewFov = 80;
      _streetViewHeading = _streetViewHeadingFor(_positions[_selected!.id]);
    });
    unawaited(_fetchStreetView(force: true));
  }

  double _distanceMeters(
    double fromLat,
    double fromLng,
    double toLat,
    double toLng,
  ) {
    const earthRadius = 6371000.0;
    final dLat = (toLat - fromLat) * math.pi / 180;
    final dLng = (toLng - fromLng) * math.pi / 180;
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(fromLat * math.pi / 180) *
            math.cos(toLat * math.pi / 180) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return earthRadius * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  double _angleDelta(double a, double b) {
    final diff = (a - b).abs() % 360;
    return diff > 180 ? 360 - diff : diff;
  }

  String _markerIconKey(
    Device device,
    Position position,
    bool selected,
    Color color,
    String? label,
  ) {
    final bucket = position.isMoving ? (position.course / 10).round() % 36 : 0;
    return '${vehicleAssetFor(device)}|${selected ? 1 : 0}|'
        '${position.isMoving ? 1 : 0}|${device.status == 'online' ? 1 : 0}|'
        '${color.toARGB32()}|$bucket|${label ?? ''}';
  }

  void _ensureMarkerIcon({
    required String key,
    required Device device,
    required Color color,
    required Color background,
    required bool selected,
    required bool moving,
    required double course,
    String? label,
  }) {
    if (_markerIcons.containsKey(key) || _markerIconsPending.contains(key)) {
      return;
    }
    _markerIconsPending.add(key);
    unawaited(() async {
      try {
        final icon = await renderVehicleMarkerIcon(
          device: device,
          color: color,
          background: background,
          selected: selected,
          moving: moving,
          course: course,
          label: label,
        );
        if (!mounted) return;
        setState(() => _markerIcons[key] = icon);
      } catch (_) {
        // O marcador padrão continua visível até o próximo frame.
      } finally {
        _markerIconsPending.remove(key);
      }
    }());
  }

  Set<Polyline> _buildTrailPolylines(AppTokens tokens) {
    final selected = _selected;
    if (!_trailVisible || selected == null || _trail.length < 2) {
      return const {};
    }
    final points =
        _trail
            .where((position) => position.deviceId == selected.id)
            .map((position) => LatLng(position.latitude, position.longitude))
            .toList();
    if (points.length < 2) return const {};
    return {
      Polyline(
        polylineId: const PolylineId('selected-trail-glow'),
        points: points,
        color: tokens.brand.withValues(alpha: 0.16),
        width: 9,
        jointType: JointType.round,
        startCap: Cap.roundCap,
        endCap: Cap.roundCap,
        zIndex: 0,
      ),
      Polyline(
        polylineId: const PolylineId('selected-trail'),
        points: points,
        color: tokens.brand.withValues(alpha: 0.82),
        width: 4,
        jointType: JointType.round,
        startCap: Cap.roundCap,
        endCap: Cap.roundCap,
        zIndex: 1,
      ),
    };
  }

  Set<Marker> _buildMarkers(AppTokens tokens) {
    final markers = <Marker>{};
    for (final device in _filteredDevices) {
      final position = _positions[device.id];
      if (position == null) continue;
      final selected = _selected?.id == device.id;
      final moving = position.isMoving;
      final online = device.status == 'online';
      final color =
          online
              ? (moving ? tokens.moving : tokens.brand)
              : tokens.textTertiary;
      final label =
          selected && device.name.trim().isNotEmpty ? device.name : null;
      final key = _markerIconKey(device, position, selected, color, label);
      final icon = _markerIcons[key];
      if (icon == null) {
        _ensureMarkerIcon(
          key: key,
          device: device,
          color: color,
          background: tokens.raised,
          selected: selected,
          moving: moving,
          course: position.course,
          label: label,
        );
      }
      markers.add(
        Marker(
          markerId: MarkerId('vehicle-${device.id}'),
          position: LatLng(position.latitude, position.longitude),
          anchor:
              selected && label != null
                  ? const Offset(0.5, 0.636)
                  : const Offset(0.5, 0.5),
          consumeTapEvents: true,
          zIndexInt: selected ? 3 : 1,
          icon:
              icon ??
              BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueYellow),
          onTap: () => _selectDevice(device),
        ),
      );
    }
    if (_alertFocusPosition != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('alert-focus'),
          position: _alertFocusPosition!,
          anchor: const Offset(0.5, 1),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueOrange,
          ),
          zIndexInt: 4,
          infoWindow: InfoWindow(
            title: 'Posição do alerta',
            snippet: [
              if (_alertFocusAt != null) formatDayTime(_alertFocusAt!),
              if (_selected != null) _selected!.name,
            ].join(' · '),
          ),
        ),
      );
    }
    return markers;
  }

  Set<Circle> _buildAnchorCircles(AppTokens tokens) {
    return _anchors.values
        .map(
          (anchor) => Circle(
            circleId: CircleId('anchor-${anchor.deviceId}'),
            center: LatLng(anchor.center.latitude, anchor.center.longitude),
            radius: anchor.radiusMeters,
            fillColor: tokens.warning.withValues(alpha: 0.06),
            strokeColor: tokens.warning.withValues(alpha: 0.55),
            strokeWidth: 2,
            zIndex: 0,
          ),
        )
        .toSet();
  }

  bool get _showMapControls {
    final media = MediaQuery.of(context);
    return media.size.height >= 820 ||
        (media.size.height >= 700 && media.textScaler.scale(1) <= 1.15);
  }

  bool get _shouldOpenCardExpanded {
    final media = MediaQuery.of(context);
    return media.size.height >= 900 && media.textScaler.scale(1) <= 1.15;
  }

  double get _mapBottomInset {
    final textScale =
        MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5).toDouble();
    final extra = (textScale - 1) * 60;
    if (_streetViewActive) return 350 + extra;
    if (_selected != null) {
      if (_vehicleCardExpanded) return 450 + extra;
      return (_selected!.status == 'online' ? 260 : 320) + extra;
    }
    return 160;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final selectedPosition =
        _selected == null ? null : _positions[_selected!.id];

    return Scaffold(
      backgroundColor: tokens.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          GoogleMap(
            initialCameraPosition: const CameraPosition(
              target: LatLng(-23.550520, -46.633308),
              zoom: 12.2,
            ),
            onMapCreated: _onMapCreated,
            onCameraMove: (camera) {
              _cameraZoom = camera.zoom;
              _cameraTarget = camera.target;
            },
            onCameraMoveStarted: _onCameraMoveStarted,
            onCameraIdle: _onCameraIdle,
            onTap: (_) => _clearSelection(),
            mapType: _mapStyle.googleMapType,
            style: _mapStyle.googleStyleJson,
            trafficEnabled: _trafficEnabled,
            buildingsEnabled: _buildingsEnabled,
            indoorViewEnabled: false,
            myLocationEnabled: false,
            compassEnabled: true,
            mapToolbarEnabled: false,
            zoomControlsEnabled: false,
            mapTypeControlEnabled: false,
            zoomGesturesEnabled: true,
            scrollGesturesEnabled: true,
            rotateGesturesEnabled: false,
            tiltGesturesEnabled: true,
            padding: EdgeInsets.only(
              top: MediaQuery.sizeOf(context).width < 430 ? 190 : 150,
              bottom: _mapBottomInset,
            ),
            markers: _buildMarkers(tokens),
            polylines: _buildTrailPolylines(tokens),
            circles: _buildAnchorCircles(tokens),
          ),
          if (_loading && _devices.isEmpty)
            Center(
              child: AppGlass(
                padding: const EdgeInsets.all(AppSpace.sm),
                radius: AppRadius.md,
                child: const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          _buildMapScrim(tokens),
          _buildTopOverlay(tokens),
          if (_showMapControls) _buildMapControls(tokens),
          _buildBottomPanel(tokens, selectedPosition),
        ],
      ),
    );
  }

  Widget _buildMapScrim(AppTokens tokens) {
    return Positioned.fill(
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                tokens.background.withValues(alpha: 0.82),
                tokens.background.withValues(alpha: 0.0),
                Colors.transparent,
                Colors.transparent,
              ],
              stops: const [0, 0.20, 0.42, 1],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopOverlay(AppTokens tokens) {
    final statusColor = switch (_socketStatus) {
      SocketStatus.connected => tokens.moving,
      SocketStatus.connecting || SocketStatus.reconnecting => tokens.warning,
      _ => tokens.critical,
    };
    final statusLabel = switch (_socketStatus) {
      SocketStatus.connected => 'AO VIVO',
      SocketStatus.connecting => 'CONECTANDO',
      SocketStatus.reconnecting => 'RECONECTANDO',
      SocketStatus.error => 'SEM TEMPO REAL',
      SocketStatus.disconnected => 'OFFLINE',
    };

    final compactHeader = MediaQuery.sizeOf(context).width < 430;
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
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppGlass(
                padding: const EdgeInsets.fromLTRB(AppSpace.sm, 10, 6, 10),
                radius: AppRadius.lg,
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: tokens.brandSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Image.asset(
                        AppConfig.logoAsset,
                        fit: BoxFit.contain,
                        errorBuilder:
                            (_, _, _) => Icon(
                              Icons.gps_fixed_rounded,
                              color: tokens.brand,
                              size: 17,
                            ),
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Frota ao vivo',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: AppType.serif,
                              fontSize: 22,
                              height: 1.12,
                              color: tokens.text,
                            ),
                          ),
                          const SizedBox(height: 2),
                          if (compactHeader)
                            StatusPill(
                              label: statusLabel,
                              color: statusColor,
                              compact: true,
                            )
                          else
                            Text(
                              '${_devices.length} veículos · $_movingCount em movimento',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(
                                context,
                              ).textTheme.bodySmall?.copyWith(
                                color: tokens.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (!compactHeader) ...[
                      const SizedBox(width: AppSpace.xs),
                      StatusPill(
                        label: statusLabel,
                        color: statusColor,
                        compact: true,
                      ),
                    ],
                    AppIconButton(
                      icon: Icons.refresh_rounded,
                      iconSize: 19,
                      tooltip: 'Atualizar frota',
                      onPressed: () => _load(showSpinner: false),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.xs),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    AppChip(
                      label: 'Todos',
                      count: _devices.length,
                      selected: _filter == 'all',
                      onTap: () => _setFilter('all'),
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
            ],
          ),
        ),
      ),
    );
  }

  void _setFilter(String value) {
    if (_filter == value) return;
    AppHaptics.select();
    setState(() => _filter = value);
  }

  Widget _buildMapControls(AppTokens tokens) {
    return Positioned(
      top: 168,
      right: AppSpace.sm,
      child: AppGlass(
        padding: const EdgeInsets.all(4),
        radius: AppRadius.md,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _MapControlButton(
              icon: Icons.add_rounded,
              tooltip: 'Aproximar',
              onTap: () => _zoomBy(1),
            ),
            _controlDivider(tokens),
            _MapControlButton(
              icon: Icons.remove_rounded,
              tooltip: 'Afastar',
              onTap: () => _zoomBy(-1),
            ),
            _controlDivider(tokens),
            _MapControlButton(
              icon:
                  _followSelected
                      ? Icons.gps_fixed_rounded
                      : Icons.gps_not_fixed_rounded,
              tooltip:
                  _selected == null
                      ? 'Enquadrar frota'
                      : (_followSelected
                          ? 'Parar de seguir o veículo'
                          : 'Seguir veículo'),
              active: _followSelected,
              onTap: _toggleFollow,
            ),
            _controlDivider(tokens),
            _MapControlButton(
              icon: Icons.layers_outlined,
              tooltip: 'Camadas do mapa',
              onTap: _showMapStylePicker,
            ),
            _controlDivider(tokens),
            _MapControlButton(
              icon: Icons.streetview_rounded,
              tooltip:
                  _streetViewActive
                      ? 'Fechar Street View'
                      : 'Street View do veículo',
              active: _streetViewActive,
              onTap: _toggleStreetView,
            ),
          ],
        ),
      ),
    );
  }

  Widget _controlDivider(AppTokens tokens) {
    return Container(width: 18, height: 1, color: tokens.hairline);
  }

  Widget _buildBottomPanel(AppTokens tokens, Position? selectedPosition) {
    Widget content;
    if (_error != null && _devices.isEmpty) {
      content = AppGlass(
        key: const ValueKey('error'),
        padding: const EdgeInsets.all(AppSpace.md),
        child: Row(
          children: [
            Icon(Icons.cloud_off_rounded, size: 22, color: tokens.critical),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Frota indisponível',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    _error!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: tokens.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            AppButton(
              label: 'Tentar',
              variant: AppButtonVariant.secondary,
              height: 44,
              expand: false,
              onPressed: _load,
            ),
          ],
        ),
      );
    } else if (_loading && _devices.isEmpty) {
      content = const AppGlass(
        key: ValueKey('loading'),
        padding: EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: AppSpace.sm),
            Text('Carregando frota…'),
          ],
        ),
      );
    } else if (_streetViewActive && _selected != null) {
      final device = _selected!;
      content = StreetViewCard(
        device: device,
        position: selectedPosition,
        imageBytes: _streetViewImage,
        pano: _streetViewPano,
        heading: _streetViewHeading,
        pitch: _streetViewPitch,
        fov: _streetViewFov,
        loading: _streetViewLoading,
        unavailable: _streetViewUnavailable,
        error: _streetViewError,
        onClose: _closeStreetView,
        onLook: _onStreetViewLook,
        onLookEnd: _onStreetViewLookEnd,
        onResetLook: _resetStreetViewLook,
        onRetry: () => unawaited(_fetchStreetView(force: true)),
        onDetails: () => _openDetails(device, selectedPosition),
      );
    } else if (_selected == null) {
      content = _buildFleetSummary(tokens);
    } else {
      content = _buildVehicleCard(_selected!, selectedPosition);
    }

    return Positioned(
      left: AppSpace.sm,
      right: AppSpace.sm,
      bottom: AppSpace.sm,
      child: AnimatedSwitcher(
        duration: AppMotion.maybe(context, AppMotion.medium),
        switchInCurve: AppMotion.easeOut,
        switchOutCurve: AppMotion.easeInOut,
        transitionBuilder: (child, animation) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: AppMotion.easeOut,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.05),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
        child: content,
      ),
    );
  }

  Widget _buildFleetSummary(AppTokens tokens) {
    return AppGlass(
      key: const ValueKey('summary'),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      child: Row(
        children: [
          PulseDot(
            color: _movingCount > 0 ? tokens.moving : tokens.textTertiary,
            size: 6,
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_devices.length} veículos na frota',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  '$_movingCount em movimento · $_onlineCount online',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: tokens.textSecondary,
                    fontSize: 11,
                  ),
                ),
                Text(
                  'Google Maps · ${_mapStyle.label}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppType.sans,
                    fontSize: 8,
                    color: tokens.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          AppIconButton(
            icon: Icons.fit_screen_rounded,
            filled: true,
            tooltip: 'Enquadrar frota',
            onPressed: _fitAll,
          ),
        ],
      ),
    );
  }

  Widget _buildVehicleCard(Device device, Position? position) {
    final allowExpanded = MediaQuery.sizeOf(context).height >= 700;
    return VehicleCard(
      key: ValueKey('vehicle-${device.id}'),
      device: device,
      position: position,
      expanded: allowExpanded && _vehicleCardExpanded,
      allowExpanded: allowExpanded,
      followSelected: _followSelected,
      trailVisible: _trailVisible,
      anchorRadius: _anchors[device.id]?.radiusMeters,
      onExpandedChanged: (value) => _toggleVehicleCard(expanded: value),
      onClose: _clearSelection,
      onFollow: _toggleFollow,
      onTrail: _toggleTrail,
      onReplay: () => _openReplay(device),
      onAlerts: () => _openAlerts(device),
      onDetails: () => _openDetails(device, position),
      onFocus: _focusSelectedVehicle,
    );
  }

  Future<void> _openReplay(Device device) async {
    await Navigator.of(context).push(
      AppPageRoute(builder: (_) => RouteReplayScreen(initialDevice: device)),
    );
  }

  Future<void> _openDetails(Device device, Position? position) async {
    await Navigator.of(context).push(
      AppPageRoute(
        builder: (_) => VehicleDetailScreen(device: device, position: position),
      ),
    );
    if (!mounted) return;
    _load(showSpinner: false);
  }

  Future<void> _showMapStylePicker() async {
    final result = await showMapLayerSheet(
      context,
      initialStyle: _mapStyle,
      traffic: _trafficEnabled,
      buildings: _buildingsEnabled,
    );
    if (result == null || !mounted) return;
    AppHaptics.success();
    setState(() {
      _mapStyle = result.style;
      _mapStyleChosen = true;
      _trafficEnabled = result.traffic;
      _buildingsEnabled = result.buildings;
    });
  }
}

class _MapControlButton extends StatelessWidget {
  const _MapControlButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Tooltip(
      message: tooltip,
      child: AppPressable(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        scale: 0.94,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: active ? tokens.brandSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: Icon(
            icon,
            size: 19,
            color: active ? tokens.brand : tokens.textSecondary,
          ),
        ),
      ),
    );
  }
}

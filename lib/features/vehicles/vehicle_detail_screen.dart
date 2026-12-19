import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:traccar_manager/core/services/app_navigation_controller.dart';
import 'package:latlong2/latlong.dart';
import 'package:traccar_manager/core/models/anchor_geofence.dart';
import 'package:traccar_manager/core/models/device.dart';
import 'package:traccar_manager/core/models/position.dart';
import 'package:traccar_manager/core/services/traccar_api_service.dart';
import 'package:traccar_manager/core/services/traccar_socket_service.dart';
import 'package:traccar_manager/core/motion/app_motion.dart';
import 'package:traccar_manager/core/routes/app_page_route.dart';
import 'package:traccar_manager/core/theme/app_theme.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/app_type.dart';
import 'package:traccar_manager/core/utils/formatters.dart';
import 'package:traccar_manager/core/widgets/app_buttons.dart';
import 'package:traccar_manager/core/widgets/app_chrome.dart';
import 'package:traccar_manager/core/widgets/app_pressable.dart';
import 'package:traccar_manager/core/widgets/app_surface.dart';
import 'package:traccar_manager/core/widgets/app_ui.dart';
import 'package:traccar_manager/features/history/route_replay_screen.dart';
import 'package:traccar_manager/features/vehicles/anchor_sheets.dart';
import 'package:traccar_manager/features/vehicles/lock_safety_sheet.dart';
import 'package:traccar_manager/features/vehicles/vehicle_report_screen.dart';

class VehicleDetailScreen extends StatefulWidget {
  const VehicleDetailScreen({super.key, required this.device, this.position});

  final Device device;
  final Position? position;

  @override
  State<VehicleDetailScreen> createState() => _VehicleDetailScreenState();
}

class _VehicleDetailScreenState extends State<VehicleDetailScreen> {
  final _api = TraccarApiService();
  final _socket = TraccarSocketService();

  late Device _device = widget.device;
  late Position? _position = widget.position;
  late bool _blocked = widget.position?.isBlocked ?? widget.device.isBlocked;
  bool? _pendingBlocked;

  AnchorGeofence? _anchorGeofence;
  bool _commandLoading = false;
  bool _anchorLoading = false;
  bool _refreshing = false;
  String? _error;
  bool _checkingAnchor = false;

  StreamSubscription<List<Position>>? _positionsSubscription;
  StreamSubscription<List<Device>>? _devicesSubscription;

  @override
  void initState() {
    super.initState();
    _positionsSubscription = _socket.positionsStream.listen((positions) {
      if (!mounted) return;
      for (final position in positions) {
        if (position.deviceId != _device.id) continue;
        setState(() {
          _position = position;
          final blocked = position.blocked;
          if (blocked != null) _applyBlocked(blocked);
        });
      }
    });
    _devicesSubscription = _socket.devicesStream.listen((devices) {
      if (!mounted) return;
      for (final device in devices) {
        if (device.id != _device.id) continue;
        setState(() {
          _device = device;
          final attributeBlocked = device.attributes['blocked'];
          if (attributeBlocked is bool) _applyBlocked(attributeBlocked);
        });
      }
    });
    _refresh(silent: true);
  }

  @override
  void dispose() {
    _positionsSubscription?.cancel();
    _devicesSubscription?.cancel();
    super.dispose();
  }

  Future<void> _refresh({bool silent = false}) async {
    if (!silent) setState(() => _refreshing = true);
    try {
      final results = await Future.wait([
        _api.getDevices(),
        _api.getPositions(deviceId: _device.id),
      ]);
      final devices = results[0] as List<Device>;
      final positions = results[1] as List<Position>;
      Device? device;
      for (final item in devices) {
        if (item.id == _device.id) {
          device = item;
          break;
        }
      }
      if (!mounted) return;
      setState(() {
        if (device != null) {
          _device = device;
          final attributeBlocked = device.attributes['blocked'];
          if (attributeBlocked is bool) _applyBlocked(attributeBlocked);
        }
        if (positions.isNotEmpty) {
          _position = positions.first;
          final blocked = positions.first.blocked;
          if (blocked != null) _applyBlocked(blocked);
        }
        _error = null;
        _refreshing = false;
      });
      await _loadAnchor();
    } on TraccarApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _refreshing = false;
        _error = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _refreshing = false;
        _error = 'Falha ao atualizar: $error';
      });
    }
  }

  Future<void> _loadAnchor() async {
    if (_checkingAnchor) return;
    _checkingAnchor = true;
    try {
      final geofences = await _api.getGeofences();
      AnchorGeofence? anchor;
      for (final geofence in geofences) {
        final parsed = AnchorGeofence.fromJson(geofence);
        if (parsed != null && parsed.deviceId == _device.id) {
          anchor = parsed;
          if (AnchorGeofence.isLegacy(geofence)) {
            unawaited(
              _api
                  .updateGeofence(
                    parsed.id,
                    AnchorGeofence.visiblePayload(geofence),
                  )
                  .catchError((_) {}),
            );
          }
          break;
        }
      }
      if (mounted) setState(() => _anchorGeofence = anchor);
    } catch (_) {
      // A consulta de cerca é secundária; não deve bloquear a tela.
    } finally {
      _checkingAnchor = false;
    }
  }

  Future<void> _requestLock() async {
    if (_commandLoading) return;
    if (_blocked) {
      await _sendLockCommand(false);
      return;
    }
    await _showLockWarning();
  }

  Future<void> _showLockWarning() async {
    final action = await showLockSafetySheet(
      context,
      device: _device,
      anchor: _anchorGeofence,
      moving: _position?.isMoving ?? false,
      speedKmh: _position?.speedKmh,
    );
    if (!mounted) return;
    if (action == 'anchor') {
      await _openAnchorFlow();
    } else if (action == 'block') {
      await _sendLockCommand(true);
    }
  }

  Future<void> _sendLockCommand(bool lock) async {
    if (_commandLoading) return;
    setState(() => _commandLoading = true);
    try {
      final success = await _api.sendRemoteLockCommand(_device.id, lock);
      if (!mounted) return;
      if (!success) {
        setState(() => _commandLoading = false);
        _showMessage(
          'O servidor recusou o comando. Verifique se o rastreador suporta '
          'engineStop/engineResume.',
          isError: true,
        );
        return;
      }

      setState(() {
        _commandLoading = false;
        _pendingBlocked = lock;
        _blocked = lock;
      });
      _showMessage(
        lock
            ? 'Comando de bloqueio enviado. Confirmando no rastreador…'
            : 'Comando de desbloqueio enviado. Confirmando no rastreador…',
      );
      unawaited(_confirmLockState(lock));
    } on TraccarApiException catch (error) {
      if (!mounted) return;
      setState(() => _commandLoading = false);
      _showMessage(error.message, isError: true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _commandLoading = false);
      _showMessage('Falha ao enviar comando: $error', isError: true);
    }
  }

  Future<void> _confirmLockState(bool expected) async {
    for (var attempt = 0; attempt < 8; attempt++) {
      await Future<void>.delayed(const Duration(seconds: 2));
      if (!mounted) return;
      try {
        final positions = await _api.getPositions(deviceId: _device.id);
        if (positions.isEmpty) continue;
        final position = positions.first;
        if (!mounted) return;
        setState(() {
          _position = position;
          final blocked = position.blocked;
          if (blocked != null) _applyBlocked(blocked);
          if (blocked == expected) _pendingBlocked = null;
        });
        if (position.blocked == expected) {
          _showMessage(
            expected
                ? 'Bloqueio confirmado pelo rastreador.'
                : 'Desbloqueio confirmado pelo rastreador.',
          );
          return;
        }
      } on TraccarApiException {
        // O WebSocket pode confirmar antes; continua tentando.
      }
    }
    if (!mounted) return;
    setState(() => _pendingBlocked = null);
    _showMessage(
      'Comando enviado, mas o rastreador ainda não confirmou o novo estado.',
      isError: true,
    );
  }

  void _applyBlocked(bool value) {
    if (_pendingBlocked != null && value != _pendingBlocked) return;
    _blocked = value;
    if (_pendingBlocked == value) _pendingBlocked = null;
  }

  Future<void> _toggleAnchor() async {
    if (_anchorLoading) return;
    await _openAnchorFlow();
  }

  Future<void> _openAnchorFlow() async {
    final anchor = _anchorGeofence;
    if (anchor != null) {
      final remove = await showAnchorDetailsSheet(
        context,
        device: _device,
        anchor: anchor,
      );
      if (remove == true) await _removeAnchor(anchor);
      return;
    }
    final position = _position;
    if (position == null) {
      _showMessage(
        'O veículo não tem posição válida para criar a âncora.',
        isError: true,
      );
      return;
    }
    final radius = await showAnchorRadiusSheet(context, device: _device);
    if (radius == null) return;
    await _createAnchor(position, radius);
  }

  Future<void> _createAnchor(Position position, double radius) async {
    if (_anchorLoading) return;
    setState(() => _anchorLoading = true);
    try {
      final created = await _api.createAnchorGeofence(
        deviceId: _device.id,
        latitude: position.latitude,
        longitude: position.longitude,
        deviceName: _device.name,
        radiusMeters: radius.round(),
      );
      final id = created['id'];
      if (id is int) {
        await _api.linkGeofence(_device.id, id);
      }
      final anchor =
          AnchorGeofence.fromJson(created) ??
          (id is int
              ? AnchorGeofence.fromCreated(
                id: id,
                deviceId: _device.id,
                name: created['name']?.toString() ?? 'Cerca âncora',
                center: LatLng(position.latitude, position.longitude),
                radiusMeters: radius,
              )
              : null);
      if (!mounted) return;
      if (anchor == null) {
        setState(() => _anchorLoading = false);
        _showMessage(
          'A âncora foi criada, mas não pôde ser lida.',
          isError: true,
        );
        return;
      }
      setState(() {
        _anchorGeofence = anchor;
        _anchorLoading = false;
      });
      AppNavigationController.instance.refreshMapData();
      AppNavigationController.instance.focusDeviceOnMap(_device.id);
      _showMessage('Âncora criada com raio de ${radius.round()} m.');
    } on TraccarApiException catch (error) {
      if (!mounted) return;
      setState(() => _anchorLoading = false);
      _showMessage(error.message, isError: true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _anchorLoading = false);
      _showMessage('Falha na cerca âncora: $error', isError: true);
    }
  }

  Future<void> _removeAnchor(AnchorGeofence anchor) async {
    if (_anchorLoading) return;
    setState(() => _anchorLoading = true);
    try {
      try {
        await _api.unlinkGeofence(_device.id, anchor.id);
      } catch (_) {}
      await _api.deleteGeofence(anchor.id);
      if (!mounted) return;
      setState(() {
        _anchorGeofence = null;
        _anchorLoading = false;
      });
      AppNavigationController.instance.refreshMapData();
      _showMessage('Cerca âncora removida.');
    } on TraccarApiException catch (error) {
      if (!mounted) return;
      setState(() => _anchorLoading = false);
      _showMessage(error.message, isError: true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _anchorLoading = false);
      _showMessage('Falha ao remover a âncora: $error', isError: true);
    }
  }

  Future<void> _shareVehicle() async {
    final position = _position;
    final buffer =
        StringBuffer()
          ..writeln('Veículo: ${_device.name}')
          ..writeln('Placa: ${_device.plateOrFallback}')
          ..writeln(
            'Status: ${_device.status == 'online' ? 'Online' : 'Offline'}',
          );
    if (position != null) {
      buffer
        ..writeln('Velocidade: ${formatSpeed(position.speedKmh)}')
        ..writeln('Ignição: ${position.ignition ? 'Ligada' : 'Desligada'}')
        ..writeln('Bloqueio: ${_blocked ? 'Ativo' : 'Liberado'}')
        ..writeln(
          'Localização: ${position.address ?? '${position.latitude}, ${position.longitude}'}',
        )
        ..writeln(
          'Mapa: https://www.google.com/maps/search/?api=1&query='
          '${position.latitude},${position.longitude}',
        );
    }
    buffer.writeln(
      'Atualizado: ${relativeTime(position?.fixTime ?? _device.lastUpdate ?? DateTime.now())}',
    );

    try {
      await SharePlus.instance.share(
        ShareParams(
          text: buffer.toString().trim(),
          subject: 'Veículo ${_device.name} • ${_device.plateOrFallback}',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      _showMessage('Não foi possível compartilhar: $error', isError: true);
    }
  }

  void _locateVehicle() {
    if (_position == null) {
      _showMessage('Sem posição válida para localizar.', isError: true);
      return;
    }
    AppNavigationController.instance.focusDeviceOnMap(_device.id);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _openMaintenance() async {
    final future = _api.getMaintenance(deviceId: _device.id);
    final tokens = AppTokens.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: tokens.raised,
      isScrollControlled: true,
      builder:
          (ctx) => SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Manutenção', style: Theme.of(ctx).textTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text(
                    _device.plateOrFallback,
                    style: Theme.of(ctx).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 14),
                  FutureBuilder<List<Map<String, dynamic>>>(
                    future: future,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 30),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      if (snapshot.hasError) {
                        return Text(
                          snapshot.error.toString(),
                          style: TextStyle(
                            color: AppTokens.of(context).critical,
                          ),
                        );
                      }
                      final items = snapshot.data ?? const [];
                      if (items.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 18),
                          child: Text(
                            'Nenhuma manutenção programada para este veículo no servidor.',
                          ),
                        );
                      }
                      return Column(
                        children:
                            items
                                .map(
                                  (item) => ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: Icon(
                                      Icons.build_outlined,
                                      color: AppTokens.of(context).warning,
                                    ),
                                    title: Text(
                                      item['name']?.toString() ?? 'Manutenção',
                                    ),
                                    subtitle: Text(
                                      '${item['type'] ?? ''} • ${item['start'] ?? ''}',
                                    ),
                                  ),
                                )
                                .toList(),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
    );
  }

  Future<void> _openReport() async {
    AppHaptics.tap();
    await Navigator.of(
      context,
    ).push(AppPageRoute(builder: (_) => VehicleReportScreen(device: _device)));
  }

  Future<void> _editDevice() async {
    final tokens = AppTokens.of(context);
    final updated = await showModalBottomSheet<Device>(
      context: context,
      backgroundColor: tokens.raised,
      isScrollControlled: true,
      builder: (ctx) => _EditDeviceSheet(device: _device, api: _api),
    );
    if (updated == null || !mounted) return;
    setState(() {
      _device = updated;
    });
    _showMessage('Dados do veículo atualizados.');
    await _refresh(silent: true);
  }

  void _openReplay() {
    AppHaptics.tap();
    Navigator.of(context).push(
      AppPageRoute(builder: (_) => RouteReplayScreen(initialDevice: _device)),
    );
  }

  void _showMessage(String message, {bool isError = false}) {
    final tokens = AppTokens.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor:
            isError ? tokens.critical.withValues(alpha: 0.96) : null,
        content: Text(
          message,
          style: isError ? const TextStyle(color: Colors.white) : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Scaffold(
      backgroundColor: tokens.background,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppTheme.overlayStyle(tokens),
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: () => _refresh(silent: true),
            color: tokens.brand,
            backgroundColor: tokens.raised,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.lg,
                AppSpace.xs,
                AppSpace.lg,
                AppSpace.xxl,
              ),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                _buildTopBar(tokens),
                const SizedBox(height: AppSpace.sm),
                _buildHero(tokens),
                if (_error != null) ...[
                  const SizedBox(height: AppSpace.sm),
                  _buildErrorBanner(_error!),
                ],
                const SizedBox(height: AppSpace.md),
                _buildLockCard(tokens),
                const SizedBox(height: AppSpace.xl),
                const SectionHeader(title: 'Ações'),
                _buildPrimaryActions(tokens),
                const SizedBox(height: AppSpace.xs),
                _buildSecondaryActions(tokens),
                const SizedBox(height: AppSpace.xl),
                const SectionHeader(title: 'Telemetria'),
                _buildMetrics(tokens),
                const SizedBox(height: AppSpace.xl),
                const SectionHeader(title: 'Localização'),
                _buildLocation(tokens),
                const SizedBox(height: AppSpace.xl),
                const SectionHeader(title: 'Informações do rastreador'),
                _buildTrackerInfo(tokens),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(AppTokens tokens) {
    return Row(
      children: [
        const AppBackButton(),
        const Spacer(),
        AppIconButton(
          icon: Icons.ios_share_rounded,
          tooltip: 'Compartilhar veículo',
          onPressed: _shareVehicle,
        ),
        const SizedBox(width: AppSpace.xxs),
        AppIconButton(
          icon: Icons.refresh_rounded,
          tooltip: 'Atualizar veículo',
          onPressed: _refreshing ? null : () => _refresh(),
        ),
      ],
    );
  }

  Widget _buildHero(AppTokens tokens) {
    final online = _device.status == 'online';
    final moving = _position?.isMoving ?? false;
    final statusColor =
        online ? (moving ? tokens.moving : tokens.brand) : tokens.textTertiary;
    final statusLabel =
        online ? (moving ? 'Em movimento' : 'Parado') : 'Offline';

    return AppSurface(
      raised: true,
      padding: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.md,
        AppSpace.lg,
        AppSpace.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StatusPill(label: statusLabel, color: statusColor, compact: true),
              const Spacer(),
              Text(
                _position?.fixTime == null
                    ? 'Sem posição'
                    : 'Atualizado ${relativeTime(_position!.fixTime)}',
                style: TextStyle(
                  fontFamily: AppType.sans,
                  fontSize: 11,
                  color: tokens.textTertiary,
                ),
              ),
            ],
          ),
          SizedBox(
            height: 176,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 176,
                  height: 176,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        statusColor.withValues(alpha: 0.12),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  width: double.infinity,
                  height: 160,
                  child: Image.asset(
                    vehicleAssetFor(_device),
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                    errorBuilder:
                        (_, _, _) => Icon(
                          vehicleIconFor(_device),
                          size: 62,
                          color: tokens.textTertiary,
                        ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          Text(
            _device.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.displaySmall,
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              PlateBadge(plate: _device.plateOrFallback, height: 36),
              const SizedBox(width: AppSpace.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _device.model?.isNotEmpty == true
                          ? _device.model!
                          : (_device.category ?? 'Veículo'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: tokens.textSecondary,
                      ),
                    ),
                    if ((_device.contact ?? '').isNotEmpty)
                      Text(
                        _device.contact!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: tokens.textTertiary,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLockCard(AppTokens tokens) {
    final moving = _position?.isMoving ?? false;
    final accent = _blocked ? tokens.critical : tokens.moving;
    final actionColor = _blocked ? tokens.moving : tokens.critical;
    return AppSurface(
      onTap: _commandLoading ? null : _requestLock,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(13),
                ),
                child:
                    _commandLoading
                        ? Padding(
                          padding: const EdgeInsets.all(12),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: accent,
                          ),
                        )
                        : Icon(
                          _blocked
                              ? Icons.lock_rounded
                              : Icons.lock_open_rounded,
                          size: 20,
                          color: accent,
                        ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Bloqueio remoto',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: tokens.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _blocked ? 'Ativo' : 'Liberado',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
              Text(
                _blocked ? 'Desbloquear' : 'Bloquear',
                style: TextStyle(
                  fontFamily: AppType.sans,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: actionColor,
                ),
              ),
              const SizedBox(width: 2),
              Icon(Icons.chevron_right_rounded, size: 18, color: actionColor),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _commandLoading
                ? 'Enviando comando…'
                : _blocked
                ? 'Toque para desbloquear a ignição.'
                : 'Toque para revisar os riscos e bloquear.',
            style: TextStyle(
              fontFamily: AppType.sans,
              fontSize: 10,
              color: tokens.textTertiary,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(
                Icons.anchor_rounded,
                size: 12,
                color:
                    _anchorGeofence != null ? tokens.critical : tokens.warning,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  _anchorGeofence != null
                      ? 'Âncora ativa · ${_anchorGeofence!.radiusMeters.round()} m. '
                          'Prefira a âncora ao bloqueio.'
                      : 'Prefira a cerca âncora para segurança patrimonial.',
                  maxLines: 2,
                  style: TextStyle(
                    fontFamily: AppType.sans,
                    fontSize: 10,
                    height: 1.35,
                    color: tokens.textTertiary,
                  ),
                ),
              ),
            ],
          ),
          if (moving) ...[
            const SizedBox(height: AppSpace.xs),
            Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 13,
                  color: tokens.warning,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    'Veículo em movimento: bloqueio indisponível até parar.',
                    style: TextStyle(
                      fontFamily: AppType.sans,
                      fontSize: 11,
                      color: tokens.warning,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPrimaryActions(AppTokens tokens) {
    return Row(
      children: [
        Expanded(
          child: _ActionTile(
            icon: Icons.route_outlined,
            label: 'Trajeto',
            onTap: _position == null ? null : _openReplay,
          ),
        ),
        const SizedBox(width: AppSpace.xs),
        Expanded(
          child: _ActionTile(
            icon: Icons.my_location_rounded,
            label: 'Localizar',
            onTap: _position == null ? null : _locateVehicle,
          ),
        ),
        const SizedBox(width: AppSpace.xs),
        Expanded(
          child: _ActionTile(
            icon: Icons.ios_share_rounded,
            label: 'Compartilhar',
            onTap: _shareVehicle,
          ),
        ),
      ],
    );
  }

  Widget _buildSecondaryActions(AppTokens tokens) {
    final actions = [
      (
        icon: Icons.anchor_rounded,
        label: 'Âncora',
        color: _anchorGeofence != null ? tokens.critical : tokens.warning,
        onTap: _anchorLoading ? null : _toggleAnchor,
      ),
      (
        icon: Icons.assignment_outlined,
        label: 'Relatórios',
        color: tokens.textSecondary,
        onTap: _openReport,
      ),
      (
        icon: Icons.edit_outlined,
        label: 'Editar',
        color: tokens.textSecondary,
        onTap: _editDevice,
      ),
      (
        icon: Icons.build_outlined,
        label: 'Manutenção',
        color: tokens.textSecondary,
        onTap: _openMaintenance,
      ),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.xs),
      child: Row(
        children: [
          for (var i = 0; i < actions.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: _SmallAction(
                icon: actions[i].icon,
                label: actions[i].label,
                color: actions[i].color,
                onTap: actions[i].onTap,
                loading: i == 0 && _anchorLoading,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMetrics(AppTokens tokens) {
    final speed = _position?.speedKmh;
    final battery = _position?.batteryDisplay ?? '—';
    final ignition = _position?.ignition;
    final odometer = _position?.totalDistanceKm;
    final satellites = _position?.satellites;
    final altitude = _position?.altitude;

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                label: 'Velocidade',
                value: speed == null ? '—' : '${speed.round()}',
                unit: speed == null ? null : 'km/h',
                icon: Icons.speed_rounded,
                color:
                    (_position?.isMoving ?? false)
                        ? tokens.moving
                        : tokens.text,
              ),
            ),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: _MetricCard(
                label: 'Bateria',
                value: battery,
                icon: Icons.battery_charging_full_rounded,
                color: tokens.text,
              ),
            ),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: _MetricCard(
                label: 'Ignição',
                value:
                    _position == null
                        ? '—'
                        : (ignition == true ? 'Ligada' : 'Desligada'),
                icon: Icons.power_settings_new_rounded,
                color: ignition == true ? tokens.moving : tokens.textSecondary,
                valueSize: 14,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.xs),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                label: 'Odômetro',
                value: odometer == null ? '—' : formatDistance(odometer),
                icon: Icons.route_outlined,
                color: tokens.text,
                valueSize: 14,
              ),
            ),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: _MetricCard(
                label: 'Satélites',
                value: satellites?.toString() ?? '—',
                icon: Icons.satellite_alt_outlined,
                color: tokens.text,
              ),
            ),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: _MetricCard(
                label: 'Altitude',
                value:
                    altitude == null ? '—' : '${altitude.toStringAsFixed(0)} m',
                icon: Icons.terrain_outlined,
                color: tokens.text,
                valueSize: 14,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLocation(AppTokens tokens) {
    final position = _position;
    return AppSurface(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.location_on_outlined, size: 18, color: tokens.brand),
              const SizedBox(width: AppSpace.xs),
              Expanded(
                child: Text(
                  position?.address?.isNotEmpty == true
                      ? position!.address!
                      : 'Endereço não informado pelo rastreador',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: tokens.text,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.xs),
          Row(
            children: [
              Expanded(
                child: Text(
                  position == null
                      ? 'Sem posição registrada'
                      : '${position.latitude.toStringAsFixed(5)}, '
                          '${position.longitude.toStringAsFixed(5)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: tokens.textTertiary,
                    fontSize: 11,
                  ),
                ),
              ),
              AppButton(
                label: 'Ver no mapa',
                icon: Icons.map_outlined,
                variant: AppButtonVariant.secondary,
                height: 44,
                expand: false,
                onPressed: position == null ? null : _locateVehicle,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTrackerInfo(AppTokens tokens) {
    return AppSurface(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.md,
        vertical: AppSpace.xs,
      ),
      child: Column(
        children: [
          _infoRow('Placa', _device.plateOrFallback),
          _rowDivider(tokens),
          _infoRow('ID do rastreador', _device.uniqueId),
          _rowDivider(tokens),
          _infoRow('Modelo', _device.model ?? '—'),
          _rowDivider(tokens),
          _infoRow('Categoria', _device.category ?? '—'),
          _rowDivider(tokens),
          _infoRow('Condutor', _device.contact ?? '—'),
          _rowDivider(tokens),
          _infoRow('Protocolo', _position?.protocol ?? '—'),
          _rowDivider(tokens),
          _infoRow(
            'Última atualização',
            _position == null ? '—' : formatFullDateTime(_position!.fixTime),
          ),
        ],
      ),
    );
  }

  Widget _rowDivider(AppTokens tokens) {
    return Divider(height: 1, color: tokens.hairline);
  }

  Widget _infoRow(String label, String value) {
    final tokens = AppTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: tokens.textSecondary),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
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

  Widget _buildErrorBanner(String message) {
    final tokens = AppTokens.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: tokens.warningSoft,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: tokens.warning.withValues(alpha: 0.26)),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, size: 17, color: tokens.warning),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Text(
              message,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: tokens.text),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final enabled = onTap != null;
    return AppSurface(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
      child: Column(
        children: [
          Icon(
            icon,
            size: 22,
            color: enabled ? tokens.brand : tokens.textTertiary,
          ),
          const SizedBox(height: 7),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppType.sans,
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: enabled ? tokens.textSecondary : tokens.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SmallAction extends StatelessWidget {
  const _SmallAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.loading = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return AppPressable(
      onTap: onTap,
      haptic: false,
      scale: 0.96,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: [
            if (loading)
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: color),
              )
            else
              Icon(icon, size: 22, color: color),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppType.sans,
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: tokens.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.unit,
    this.valueSize = 20,
  });

  final String label;
  final String value;
  final String? unit;
  final IconData icon;
  final Color color;
  final double valueSize;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return AppSurface(
      padding: const EdgeInsets.all(AppSpace.sm),
      radius: AppRadius.md,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 12, color: tokens.textTertiary),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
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
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.dataMedium.copyWith(
                    fontSize: valueSize,
                    color: color,
                  ),
                ),
              ),
              if (unit != null) ...[
                const SizedBox(width: 2),
                Text(
                  unit!,
                  style: TextStyle(
                    fontFamily: AppType.sans,
                    fontSize: 9,
                    color: tokens.textTertiary,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _EditDeviceSheet extends StatefulWidget {
  const _EditDeviceSheet({required this.device, required this.api});

  final Device device;
  final TraccarApiService api;

  @override
  State<_EditDeviceSheet> createState() => _EditDeviceSheetState();
}

class _EditDeviceSheetState extends State<_EditDeviceSheet> {
  late final _nameController = TextEditingController(text: widget.device.name);
  late final _plateController = TextEditingController(
    text: widget.device.plate ?? '',
  );
  late final _contactController = TextEditingController(
    text: widget.device.contact ?? '',
  );
  late final _phoneController = TextEditingController(
    text: widget.device.phone ?? '',
  );
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _plateController.dispose();
    _contactController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final updated = await widget.api.updateDevice(
        widget.device,
        name: _nameController.text,
        plate: _plateController.text,
        contact: _contactController.text,
        phone: _phoneController.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(updated);
    } on TraccarApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Falha ao salvar: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 4,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Editar veículo',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              'ID do rastreador: ${widget.device.uniqueId}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Nome do veículo'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _plateController,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Placa',
                hintText: 'ABC1D23',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _contactController,
              decoration: const InputDecoration(labelText: 'Condutor/contato'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Telefone'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(
                  fontSize: 11,
                  color: AppTokens.of(context).critical,
                ),
              ),
            ],
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _saving ? null : _save,
              child:
                  _saving
                      ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.black,
                        ),
                      )
                      : const Text('SALVAR ALTERAÇÕES'),
            ),
          ],
        ),
      ),
    );
  }
}

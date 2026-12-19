import 'package:flutter/material.dart';
import 'package:traccar_manager/core/models/device.dart';
import 'package:traccar_manager/core/models/event.dart';
import 'package:traccar_manager/core/models/position.dart';
import 'package:traccar_manager/core/services/traccar_api_service.dart';
import 'package:traccar_manager/core/utils/formatters.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/app_type.dart';
import 'package:traccar_manager/core/utils/trip_analysis.dart';
import 'package:traccar_manager/core/widgets/app_buttons.dart';
import 'package:traccar_manager/core/widgets/app_chrome.dart';
import 'package:traccar_manager/core/widgets/app_surface.dart';
import 'package:traccar_manager/core/widgets/app_ui.dart';
import 'package:traccar_manager/features/history/route_replay_screen.dart';

class VehicleReportScreen extends StatefulWidget {
  const VehicleReportScreen({super.key, required this.device});

  final Device device;

  @override
  State<VehicleReportScreen> createState() => _VehicleReportScreenState();
}

class _VehicleReportScreenState extends State<VehicleReportScreen> {
  final _api = TraccarApiService();

  List<Position> _route = [];
  List<Event> _events = [];
  TripAnalysis _analysis = TripAnalysis.empty;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  DateTime get _start {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  DateTime get _end =>
      _start.add(const Duration(days: 1)).subtract(const Duration(seconds: 1));

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final route = await _api.getRouteHistory(widget.device.id, _start, _end);
      var events = <Event>[];
      try {
        events = await _api.getEvents(
          from: _start,
          to: _end,
          deviceId: widget.device.id,
        );
      } on TraccarApiException {
        // O relatório continua útil sem os eventos.
      }
      if (!mounted) return;
      setState(() {
        _route = route;
        _events = events;
        _analysis = analyzeTrip(route);
        _loading = false;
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
        _error = 'Falha ao gerar relatório: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Scaffold(
      backgroundColor: tokens.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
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
              AppHeader(
                title: 'Relatório',
                meta: '${widget.device.plateOrFallback} · ${formatDay(_start)}',
                leading: const AppBackButton(),
                actions: [
                  AppIconButton(
                    icon: Icons.refresh_rounded,
                    tooltip: 'Atualizar relatório',
                    onPressed: _loading ? null : _load,
                  ),
                ],
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
              ),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                EmptyState(
                  icon: Icons.assignment_late_outlined,
                  title: 'Relatório indisponível',
                  message: _error!,
                  actionLabel: 'Tentar novamente',
                  onAction: _load,
                  isError: true,
                )
              else ...[
                _buildSummary(tokens),
                const SizedBox(height: AppSpace.xl),
                const SectionHeader(title: 'Alertas do dia'),
                if (_events.isEmpty)
                  AppSurface(
                    child: Text(
                      'Nenhum alerta registrado hoje para este veículo.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: tokens.textSecondary,
                      ),
                    ),
                  )
                else
                  AppSurface(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.md,
                      vertical: 2,
                    ),
                    child: Column(
                      children: [
                        for (var i = 0; i < _events.take(12).length; i++) ...[
                          if (i > 0) Divider(height: 1, color: tokens.hairline),
                          _buildAlert(_events[i], tokens),
                        ],
                      ],
                    ),
                  ),
                if (_route.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.xl),
                  AppButton(
                    label: 'Abrir replay do dia',
                    icon: Icons.play_circle_outline_rounded,
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder:
                              (_) => RouteReplayScreen(
                                initialDevice: widget.device,
                              ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummary(AppTokens tokens) {
    final empty = _route.isEmpty;
    return AppSurface(
      raised: true,
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: tokens.brandSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.assignment_outlined,
                  size: 20,
                  color: tokens.brand,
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
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 3),
                    PlateBadge(
                      plate: widget.device.plateOrFallback,
                      height: 28,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          if (empty)
            Text(
              'Sem movimentação registrada hoje.',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: tokens.textSecondary),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: _reportStat(
                    tokens,
                    'Distância',
                    formatDistance(_analysis.distanceKm),
                    Icons.straighten_rounded,
                    tokens.brand,
                  ),
                ),
                const SizedBox(width: AppSpace.xs),
                Expanded(
                  child: _reportStat(
                    tokens,
                    'Duração',
                    formatDuration(_analysis.duration),
                    Icons.schedule_rounded,
                    tokens.text,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.xs),
            Row(
              children: [
                Expanded(
                  child: _reportStat(
                    tokens,
                    'Parado',
                    formatDuration(_analysis.stoppedDuration),
                    Icons.pause_circle_outline,
                    tokens.warning,
                  ),
                ),
                const SizedBox(width: AppSpace.xs),
                Expanded(
                  child: _reportStat(
                    tokens,
                    'Vel. máxima',
                    formatSpeed(_analysis.maxSpeedKmh),
                    Icons.speed_rounded,
                    tokens.critical,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _reportStat(
    AppTokens tokens,
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return AppSurface(
      padding: const EdgeInsets.all(AppSpace.sm),
      radius: AppRadius.md,
      child: Row(
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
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
                  style: AppType.dataSmall.copyWith(fontSize: 14, color: color),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAlert(Event event, AppTokens tokens) {
    final critical = event.isAlert;
    final color = critical ? tokens.critical : tokens.info;
    final message = event.attributes['message'];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
              critical
                  ? Icons.warning_amber_rounded
                  : Icons.notifications_none_rounded,
              size: 15,
              color: color,
            ),
          ),
          const SizedBox(width: AppSpace.xs),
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
                    Text(
                      formatTime(event.serverTime),
                      style: TextStyle(
                        fontFamily: AppType.sans,
                        fontSize: 10,
                        color: tokens.textTertiary,
                      ),
                    ),
                  ],
                ),
                if (message is String && message.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    message,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: tokens.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

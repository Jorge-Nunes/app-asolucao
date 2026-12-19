import 'package:flutter/foundation.dart';

/// Coordena a navegação entre telas empilhadas e a aba principal.
///
/// Usado, por exemplo, pelos atalhos do Painel para abrir a Frota já filtrada
/// e pelo botão "Localizar" do detalhe do veículo para voltar ao mapa da frota
/// com o veículo selecionado e centralizado.
class AppNavigationController extends ChangeNotifier {
  AppNavigationController._();

  static final AppNavigationController instance = AppNavigationController._();

  static const int dashboardTab = 0;
  static const int mapTab = 1;
  static const int vehiclesTab = 2;
  static const int routesTab = 3;
  static const int alertsTab = 4;

  int _tab = dashboardTab;
  int? _focusDeviceId;
  double? _focusLatitude;
  double? _focusLongitude;
  DateTime? _focusEventTime;
  int _focusRequest = 0;
  int _refreshRequest = 0;
  String? _vehiclesFilter;
  int _vehiclesFilterRequest = 0;
  int? _alertsDeviceId;
  int _alertsFilterRequest = 0;
  int _alertsUnread = 0;

  int get tab => _tab;
  int? get focusDeviceId => _focusDeviceId;
  double? get focusLatitude => _focusLatitude;
  double? get focusLongitude => _focusLongitude;
  DateTime? get focusEventTime => _focusEventTime;
  int get focusRequest => _focusRequest;
  int get refreshRequest => _refreshRequest;
  String? get vehiclesFilter => _vehiclesFilter;
  int get vehiclesFilterRequest => _vehiclesFilterRequest;
  int? get alertsDeviceId => _alertsDeviceId;
  int get alertsFilterRequest => _alertsFilterRequest;
  int get alertsUnread => _alertsUnread;

  void selectTab(int index) {
    if (_tab == index) return;
    _tab = index;
    notifyListeners();
  }

  /// Abre a aba Frota com um filtro já aplicado (all, online, moving, stopped
  /// ou offline).
  void openVehicles(String filter) {
    _vehiclesFilter = filter;
    _vehiclesFilterRequest++;
    _tab = vehiclesTab;
    notifyListeners();
  }

  /// Abre a aba Alertas já filtrada por um veículo.
  void openAlerts({int? deviceId}) {
    _alertsDeviceId = deviceId;
    _alertsFilterRequest++;
    _tab = alertsTab;
    notifyListeners();
  }

  /// Remove o filtro por veículo da aba Alertas.
  void clearAlertsDeviceFilter() {
    if (_alertsDeviceId == null) return;
    _alertsDeviceId = null;
    _alertsFilterRequest++;
    notifyListeners();
  }

  void setAlertsUnread(int value) {
    final next = value < 0 ? 0 : value;
    if (_alertsUnread == next) return;
    _alertsUnread = next;
    notifyListeners();
  }

  void focusDeviceOnMap(
    int deviceId, {
    double? latitude,
    double? longitude,
    DateTime? at,
  }) {
    _tab = mapTab;
    _focusDeviceId = deviceId;
    _focusLatitude = latitude;
    _focusLongitude = longitude;
    _focusEventTime = at;
    _focusRequest++;
    notifyListeners();
  }

  void refreshMapData() {
    _refreshRequest++;
    notifyListeners();
  }

  void reset() {
    _tab = dashboardTab;
    _focusDeviceId = null;
    _focusLatitude = null;
    _focusLongitude = null;
    _focusEventTime = null;
    _focusRequest = 0;
    _vehiclesFilter = null;
    _vehiclesFilterRequest = 0;
    _alertsDeviceId = null;
    _alertsFilterRequest = 0;
    _alertsUnread = 0;
    notifyListeners();
  }
}

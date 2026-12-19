import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:traccar_manager/config/app_config.dart';
import 'package:traccar_manager/core/models/anchor_geofence.dart';
import 'package:traccar_manager/core/models/device.dart';
import 'package:traccar_manager/core/models/event.dart';
import 'package:traccar_manager/core/models/position.dart';

/// Erro de comunicação ou de autenticação com o servidor Traccar.
class TraccarApiException implements Exception {
  const TraccarApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

class TraccarApiService {
  static final TraccarApiService _instance = TraccarApiService._internal();
  factory TraccarApiService() => _instance;
  TraccarApiService._internal();

  final String _baseUrl = AppConfig.defaultServerUrl;
  String? _sessionCookie;

  String get baseUrl => _baseUrl;
  String? get sessionCookie => _sessionCookie;
  bool get hasSession => _sessionCookie != null && _sessionCookie!.isNotEmpty;
  Map<String, String> _headers({bool json = false}) {
    final headers = <String, String>{
      'Accept': 'application/json',
      if (json) 'Content-Type': 'application/json',
    };
    if (hasSession) {
      headers['Cookie'] = _sessionCookie!;
    }
    return headers;
  }

  void _updateCookie(http.Response response) {
    final rawCookie = response.headers['set-cookie'];
    if (rawCookie == null || rawCookie.isEmpty) return;
    final parts = rawCookie.split(',');
    final sessionPart = parts.firstWhere(
      (part) => part.toLowerCase().contains('jsessionid'),
      orElse: () => parts.first,
    );
    final index = sessionPart.indexOf(';');
    final cookie = index != -1 ? sessionPart.substring(0, index) : sessionPart;
    _sessionCookie = cookie.trim();
  }

  TraccarApiException _connectionError(Object error) {
    if (error is TimeoutException) {
      return const TraccarApiException(
        'O servidor demorou demais para responder. Verifique sua conexão.',
      );
    }
    if (error is SocketException) {
      return const TraccarApiException(
        'Não foi possível conectar ao servidor. Verifique a internet e o endereço.',
      );
    }
    if (error is http.ClientException) {
      return TraccarApiException(
        'Falha de comunicação com o servidor: ${error.message}',
      );
    }
    if (error is FormatException) {
      return const TraccarApiException(
        'O servidor respondeu em um formato inesperado.',
      );
    }
    return TraccarApiException('Erro inesperado: $error');
  }

  TraccarApiException _statusError(int statusCode) {
    switch (statusCode) {
      case 400:
        return const TraccarApiException(
          'O servidor recusou a requisição. Verifique os dados informados.',
          statusCode: 400,
        );
      case 401:
        return const TraccarApiException(
          'Usuário ou senha inválidos, ou sessão expirada.',
          statusCode: 401,
        );
      case 403:
        return const TraccarApiException(
          'Seu usuário não tem permissão para esta operação.',
          statusCode: 403,
        );
      case 404:
        return const TraccarApiException(
          'Recurso não encontrado no servidor Traccar.',
          statusCode: 404,
        );
      case 429:
        return const TraccarApiException(
          'Muitas solicitações. Aguarde alguns instantes e tente novamente.',
          statusCode: 429,
        );
      default:
        if (statusCode >= 500) {
          return TraccarApiException(
            'O servidor apresentou um erro interno ($statusCode). Tente novamente.',
            statusCode: statusCode,
          );
        }
        return TraccarApiException(
          'O servidor retornou o código HTTP $statusCode.',
          statusCode: statusCode,
        );
    }
  }

  // ===========================================================================
  // AUTENTICAÇÃO (/api/session)
  // ===========================================================================

  Future<void> login(String email, String password) async {
    final uri = Uri.parse('$_baseUrl/api/session');
    try {
      final response = await http
          .post(
            uri,
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/x-www-form-urlencoded',
            },
            body: {'email': email, 'password': password},
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        _updateCookie(response);
        if (!hasSession) {
          throw const TraccarApiException(
            'Login aceito, mas o servidor não retornou uma sessão válida.',
          );
        }
        return;
      }
      throw _statusError(response.statusCode);
    } catch (error) {
      if (error is TraccarApiException) rethrow;
      throw _connectionError(error);
    }
  }

  Future<void> logout() async {
    if (hasSession) {
      try {
        await http
            .delete(Uri.parse('$_baseUrl/api/session'), headers: _headers())
            .timeout(const Duration(seconds: 8));
      } catch (_) {
        // Logout local sempre deve funcionar, mesmo com o servidor offline.
      }
    }
    _sessionCookie = null;
  }

  // ===========================================================================
  // USUÁRIO ATUAL / TOKENS DE NOTIFICAÇÃO
  // ===========================================================================

  Future<Map<String, dynamic>> getSessionUser() async {
    try {
      final response = await http
          .get(Uri.parse('$_baseUrl/api/session'), headers: _headers())
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw _statusError(response.statusCode);
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const TraccarApiException('Resposta inesperada em /api/session.');
      }
      return decoded;
    } catch (error) {
      if (error is TraccarApiException) rethrow;
      throw _connectionError(error);
    }
  }

  /// Atualiza o próprio perfil do usuário autenticado.
  ///
  /// Preserva os demais campos e atributos (por exemplo, `notificationTokens`)
  /// e grava o avatar escolhido em `attributes.avatar`. Um id vazio remove o
  /// avatar e volta para as iniciais.
  Future<Map<String, dynamic>> updateSessionUser({
    required String name,
    required String phone,
    String? avatarId,
  }) async {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      throw const TraccarApiException('Informe seu nome.');
    }
    final user = await getSessionUser();
    final attributes = _attributesMap(user['attributes']);
    final avatar = avatarId?.trim() ?? '';
    if (avatar.isEmpty) {
      attributes.remove('avatar');
    } else {
      attributes['avatar'] = avatar;
    }

    final updated = <String, dynamic>{
      ...user,
      'name': normalizedName,
      'attributes': attributes,
    };
    final normalizedPhone = phone.trim();
    if (normalizedPhone.isEmpty) {
      updated.remove('phone');
    } else {
      updated['phone'] = normalizedPhone;
    }
    return _updateUser(updated);
  }

  /// Salva o Installation ID do Firebase em `notificationTokens`.
  ///
  /// O Traccar usa esse atributo para entregar as notificações push. Vários
  /// aparelhos podem usar a mesma conta, por isso o valor é uma lista.
  Future<bool> registerNotificationToken(String token) async {
    final normalized = token.trim();
    if (normalized.isEmpty || !hasSession) return false;

    final user = await getSessionUser();
    final userId = user['id'];
    if (userId is! num) {
      throw const TraccarApiException(
        'Não foi possível identificar o usuário da sessão.',
      );
    }

    final attributes = _attributesMap(user['attributes']);
    final tokens = _notificationTokens(attributes['notificationTokens']);
    if (tokens.contains(normalized)) return true;

    tokens.add(normalized);
    attributes['notificationTokens'] = tokens.join(',');
    final updated = await _updateUser({...user, 'attributes': attributes});
    final saved = _notificationTokens(
      _attributesMap(updated['attributes'])['notificationTokens'],
    );
    return saved.contains(normalized);
  }

  Future<void> unregisterNotificationToken(String token) async {
    final normalized = token.trim();
    if (normalized.isEmpty || !hasSession) return;

    final user = await getSessionUser();
    final attributes = _attributesMap(user['attributes']);
    final tokens = _notificationTokens(attributes['notificationTokens']);
    if (!tokens.remove(normalized)) return;

    if (tokens.isEmpty) {
      attributes.remove('notificationTokens');
    } else {
      attributes['notificationTokens'] = tokens.join(',');
    }
    await _updateUser({...user, 'attributes': attributes});
  }

  Future<Map<String, dynamic>> _updateUser(Map<String, dynamic> user) async {
    final userId = user['id'];
    if (userId is! num) {
      throw const TraccarApiException(
        'Não foi possível identificar o usuário da sessão.',
      );
    }
    try {
      final response = await http
          .put(
            Uri.parse('$_baseUrl/api/users/${userId.toInt()}'),
            headers: _headers(json: true),
            body: jsonEncode(user),
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw _statusError(response.statusCode);
      }
      if (response.body.trim().isEmpty) return user;
      final decoded = jsonDecode(response.body);
      return decoded is Map<String, dynamic> ? decoded : user;
    } catch (error) {
      if (error is TraccarApiException) rethrow;
      throw _connectionError(error);
    }
  }

  Map<String, dynamic> _attributesMap(Object? value) {
    if (value is Map) {
      return value.map((key, entry) => MapEntry('$key', entry));
    }
    return <String, dynamic>{};
  }

  Set<String> _notificationTokens(Object? value) {
    if (value is Iterable) {
      return value
          .map((entry) => '$entry'.trim())
          .where((entry) => entry.isNotEmpty)
          .toSet();
    }
    if (value is String) {
      return value
          .split(',')
          .map((entry) => entry.trim())
          .where((entry) => entry.isNotEmpty)
          .toSet();
    }
    return <String>{};
  }

  // ===========================================================================
  // DISPOSITIVOS (/api/devices)
  // ===========================================================================

  Future<List<Device>> getDevices() async {
    try {
      final response = await http
          .get(Uri.parse('$_baseUrl/api/devices'), headers: _headers())
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw _statusError(response.statusCode);
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! List) {
        throw const TraccarApiException('Resposta inesperada em /api/devices.');
      }
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(Device.fromJson)
          .toList();
    } catch (error) {
      if (error is TraccarApiException) rethrow;
      throw _connectionError(error);
    }
  }

  // ===========================================================================
  // POSIÇÕES (/api/positions)
  // ===========================================================================

  Future<List<Position>> getPositions({int? deviceId}) async {
    final uri = Uri.parse('$_baseUrl/api/positions').replace(
      queryParameters: deviceId == null ? null : {'deviceId': '$deviceId'},
    );
    try {
      final response = await http
          .get(uri, headers: _headers())
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw _statusError(response.statusCode);
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! List) {
        throw const TraccarApiException(
          'Resposta inesperada em /api/positions.',
        );
      }
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(Position.fromJson)
          .toList();
    } catch (error) {
      if (error is TraccarApiException) rethrow;
      throw _connectionError(error);
    }
  }

  // ===========================================================================
  // EVENTOS / ALERTAS (/api/events)
  // ===========================================================================

  Future<List<Event>> getEvents({
    required DateTime from,
    required DateTime to,
    int? deviceId,
  }) async {
    final query = {
      'from': from.toUtc().toIso8601String(),
      'to': to.toUtc().toIso8601String(),
      if (deviceId != null) 'deviceId': '$deviceId',
    };
    try {
      // Traccar 6.x expõe os eventos pelo relatório. Versões anteriores
      // também aceitam /api/events; mantemos o fallback para compatibilidade.
      var response = await http
          .get(
            Uri.parse(
              '$_baseUrl/api/reports/events',
            ).replace(queryParameters: query),
            headers: _headers(),
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode == 404) {
        response = await http
            .get(
              Uri.parse('$_baseUrl/api/events').replace(queryParameters: query),
              headers: _headers(),
            )
            .timeout(const Duration(seconds: 20));
      }
      if (response.statusCode == 204 || response.statusCode == 400) {
        return [];
      }
      if (response.statusCode != 200) {
        throw _statusError(response.statusCode);
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! List) {
        throw const TraccarApiException(
          'Resposta inesperada em /api/reports/events.',
        );
      }
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(Event.fromJson)
          .toList()
        ..sort((a, b) => b.serverTime.compareTo(a.serverTime));
    } catch (error) {
      if (error is TraccarApiException) rethrow;
      throw _connectionError(error);
    }
  }

  // ===========================================================================
  // EDIÇÃO DE DISPOSITIVO (/api/devices/{id})
  // ===========================================================================

  Future<Device> updateDevice(
    Device device, {
    String? name,
    String? contact,
    String? phone,
    String? plate,
  }) async {
    final updatedAttributes = Map<String, dynamic>.from(device.attributes);
    if (plate != null && plate.trim().isNotEmpty) {
      updatedAttributes['placa'] = plate.trim().toUpperCase();
    }
    final updated = device.copyWith(
      name: name?.trim().isEmpty == true ? device.name : name?.trim(),
      contact: contact?.trim(),
      phone: phone?.trim(),
      attributes: updatedAttributes,
    );

    try {
      final response = await http
          .put(
            Uri.parse('$_baseUrl/api/devices/${device.id}'),
            headers: _headers(json: true),
            body: jsonEncode(updated.toJson()),
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw _statusError(response.statusCode);
      }
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        return Device.fromJson(decoded);
      }
      return updated;
    } catch (error) {
      if (error is TraccarApiException) rethrow;
      throw _connectionError(error);
    }
  }

  // ===========================================================================
  // GEOFENCES / CERCA ÂNCORA (/api/geofences e /api/permissions)
  // ===========================================================================

  Future<List<Map<String, dynamic>>> getGeofences() async {
    try {
      final response = await http
          .get(Uri.parse('$_baseUrl/api/geofences'), headers: _headers())
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw _statusError(response.statusCode);
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! List) {
        throw const TraccarApiException(
          'Resposta inesperada em /api/geofences.',
        );
      }
      return decoded.whereType<Map<String, dynamic>>().toList();
    } catch (error) {
      if (error is TraccarApiException) rethrow;
      throw _connectionError(error);
    }
  }

  Future<Map<String, dynamic>> createAnchorGeofence({
    required int deviceId,
    required double latitude,
    required double longitude,
    required String deviceName,
    int radiusMeters = 150,
  }) async {
    try {
      final body = {
        'name': 'Cerca \u2022 $deviceName',
        'description': AnchorGeofence.appDescription,
        'area': 'CIRCLE ($latitude $longitude, $radiusMeters)',
        'calendarId': 0,
        'attributes': {'deviceId': deviceId, 'appAnchor': true},
      };
      final response = await http
          .post(
            Uri.parse('$_baseUrl/api/geofences'),
            headers: _headers(json: true),
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _statusError(response.statusCode);
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const TraccarApiException(
          'O servidor não retornou a cerca criada.',
        );
      }
      return decoded;
    } catch (error) {
      if (error is TraccarApiException) rethrow;
      throw _connectionError(error);
    }
  }

  Future<void> updateGeofence(
    int geofenceId,
    Map<String, dynamic> geofence,
  ) async {
    try {
      final response = await http
          .put(
            Uri.parse('$_baseUrl/api/geofences/$geofenceId'),
            headers: _headers(json: true),
            body: jsonEncode(geofence),
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _statusError(response.statusCode);
      }
    } catch (error) {
      if (error is TraccarApiException) rethrow;
      throw _connectionError(error);
    }
  }

  Future<void> linkGeofence(int deviceId, int geofenceId) async {
    try {
      final response = await http
          .post(
            Uri.parse('$_baseUrl/api/permissions'),
            headers: _headers(json: true),
            body: jsonEncode({'deviceId': deviceId, 'geofenceId': geofenceId}),
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _statusError(response.statusCode);
      }
    } catch (error) {
      if (error is TraccarApiException) rethrow;
      throw _connectionError(error);
    }
  }

  Future<void> unlinkGeofence(int deviceId, int geofenceId) async {
    try {
      final response = await http
          .delete(
            Uri.parse('$_baseUrl/api/permissions'),
            headers: _headers(json: true),
            body: jsonEncode({'deviceId': deviceId, 'geofenceId': geofenceId}),
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _statusError(response.statusCode);
      }
    } catch (error) {
      if (error is TraccarApiException) rethrow;
      throw _connectionError(error);
    }
  }

  Future<void> deleteGeofence(int geofenceId) async {
    try {
      final response = await http
          .delete(
            Uri.parse('$_baseUrl/api/geofences/$geofenceId'),
            headers: _headers(),
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _statusError(response.statusCode);
      }
    } catch (error) {
      if (error is TraccarApiException) rethrow;
      throw _connectionError(error);
    }
  }

  // ===========================================================================
  // MANUTENÇÃO (/api/maintenance)
  // ===========================================================================

  Future<List<Map<String, dynamic>>> getMaintenance({int? deviceId}) async {
    try {
      final uri = Uri.parse('$_baseUrl/api/maintenance').replace(
        queryParameters: deviceId == null ? null : {'deviceId': '$deviceId'},
      );
      final response = await http
          .get(uri, headers: _headers())
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw _statusError(response.statusCode);
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! List) {
        throw const TraccarApiException(
          'Resposta inesperada em /api/maintenance.',
        );
      }
      return decoded.whereType<Map<String, dynamic>>().toList();
    } catch (error) {
      if (error is TraccarApiException) rethrow;
      throw _connectionError(error);
    }
  }

  // ===========================================================================
  // COMANDOS (/api/commands/send)
  // ===========================================================================

  Future<bool> sendRemoteLockCommand(int deviceId, bool lock) async {
    try {
      final response = await http
          .post(
            Uri.parse('$_baseUrl/api/commands/send'),
            headers: _headers(json: true),
            body: jsonEncode({
              'deviceId': deviceId,
              'type': lock ? 'engineStop' : 'engineResume',
              'attributes': <String, dynamic>{},
            }),
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return true;
      }
      if (response.statusCode == 401) {
        throw _statusError(401);
      }
      return false;
    } catch (error) {
      if (error is TraccarApiException) rethrow;
      throw _connectionError(error);
    }
  }

  // ===========================================================================
  // HISTÓRICO DE ROTA (/api/reports/route)
  // ===========================================================================

  Future<List<Position>> getRouteHistory(
    int deviceId,
    DateTime from,
    DateTime to,
  ) async {
    final uri = Uri.parse('$_baseUrl/api/reports/route').replace(
      queryParameters: {
        'deviceId': '$deviceId',
        'from': from.toUtc().toIso8601String(),
        'to': to.toUtc().toIso8601String(),
      },
    );
    try {
      final response = await http
          .get(uri, headers: _headers())
          .timeout(const Duration(seconds: 30));
      if (response.statusCode == 204 ||
          response.statusCode == 400 ||
          response.statusCode == 404) {
        // O relatório do Traccar responde 400/"No data" quando não há posições
        // no intervalo. Isso é um resultado vazio, não uma falha de conexão.
        return [];
      }
      if (response.statusCode != 200) {
        throw _statusError(response.statusCode);
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! List) {
        throw const TraccarApiException(
          'Resposta inesperada em /api/reports/route.',
        );
      }
      final positions =
          decoded
              .whereType<Map<String, dynamic>>()
              .map(Position.fromJson)
              .where(
                (position) => position.latitude != 0 || position.longitude != 0,
              )
              .toList()
            ..sort((a, b) => a.fixTime.compareTo(b.fixTime));
      return positions;
    } catch (error) {
      if (error is TraccarApiException) rethrow;
      throw _connectionError(error);
    }
  }
}

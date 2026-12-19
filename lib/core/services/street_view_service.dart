import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:traccar_manager/config/app_config.dart';

/// Panorama encontrado pelo Street View Static para uma coordenada.
class StreetViewPano {
  const StreetViewPano({
    required this.panoId,
    required this.latitude,
    required this.longitude,
    this.date,
  });

  final String panoId;
  final double latitude;
  final double longitude;
  final String? date;
}

class StreetViewException implements Exception {
  const StreetViewException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Consome as APIs Street View Static e Street View Metadata.
///
/// A mesma chave do Maps SDK é usada aqui. No white-label, a chave vem do
/// `brand_config.json` e é gerada em [AppConfig.googleMapsApiKey].
class StreetViewService {
  StreetViewService({http.Client? client, String? apiKey})
    : _client = client ?? http.Client(),
      _apiKey = (apiKey ?? AppConfig.googleMapsApiKey).trim();

  static const _host = 'maps.googleapis.com';
  static const _timeout = Duration(seconds: 14);

  final http.Client _client;
  final String _apiKey;

  bool get isConfigured => _apiKey.isNotEmpty;

  /// Retorna `null` quando não há cobertura de Street View no ponto.
  Future<StreetViewPano?> fetchPano({
    required double latitude,
    required double longitude,
  }) async {
    _ensureConfigured();
    final uri = Uri.https(_host, '/maps/api/streetview/metadata', {
      'location': '$latitude,$longitude',
      'source': 'outdoor',
      'key': _apiKey,
    });

    final response = await _client.get(uri).timeout(_timeout);
    if (response.statusCode != 200) {
      throw StreetViewException(
        'Street View indisponível agora (${response.statusCode}).',
      );
    }

    final payload = jsonDecode(response.body);
    if (payload is! Map<String, dynamic>) {
      throw const StreetViewException('Resposta inválida do Street View.');
    }

    final status = payload['status'] as String? ?? '';
    if (status == 'ZERO_RESULTS' || status == 'NOT_FOUND') return null;
    if (status != 'OK') {
      throw StreetViewException(
        payload['error_message'] as String? ??
            'Street View indisponível nesta posição.',
      );
    }

    final panoId = payload['pano_id'] as String? ?? '';
    final location = payload['location'];
    if (panoId.isEmpty || location is! Map<String, dynamic>) return null;

    return StreetViewPano(
      panoId: panoId,
      latitude: (location['lat'] as num?)?.toDouble() ?? latitude,
      longitude: (location['lng'] as num?)?.toDouble() ?? longitude,
      date: payload['date'] as String?,
    );
  }

  Future<Uint8List> fetchImage({
    required String panoId,
    required double heading,
    double pitch = 0,
    double fov = 80,
  }) async {
    _ensureConfigured();
    final uri = Uri.https(_host, '/maps/api/streetview', {
      'size': '640x360',
      'pano': panoId,
      'heading': '${heading.round() % 360}',
      'pitch': '${pitch.round()}',
      'fov': '${fov.round()}',
      'source': 'outdoor',
      'return_error_code': 'true',
      'key': _apiKey,
    });

    final response = await _client.get(uri).timeout(_timeout);
    final contentType = response.headers['content-type'] ?? '';
    if (response.statusCode != 200 || !contentType.startsWith('image/')) {
      throw StreetViewException(
        'Não foi possível carregar a imagem do Street View.',
      );
    }
    return response.bodyBytes;
  }

  void _ensureConfigured() {
    if (!isConfigured) {
      throw const StreetViewException(
        'Street View não configurado para esta frota.',
      );
    }
  }

  void dispose() => _client.close();
}

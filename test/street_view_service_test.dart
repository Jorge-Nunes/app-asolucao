import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:traccar_manager/core/services/street_view_service.dart';

void main() {
  group('StreetViewService', () {
    test('lê o panorama e monta a imagem com rumo', () async {
      final requests = <Uri>[];
      final client = MockClient((request) async {
        requests.add(request.url);
        if (request.url.path.endsWith('/metadata')) {
          return http.Response(
            jsonEncode({
              'status': 'OK',
              'pano_id': 'pano-123',
              'date': '2024-06',
              'location': {'lat': -23.44836, 'lng': -46.72065},
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response.bytes(
          [1, 2, 3, 4],
          200,
          headers: {'content-type': 'image/jpeg'},
        );
      });
      final service = StreetViewService(client: client, apiKey: 'test-key');

      final pano = await service.fetchPano(
        latitude: -23.4484,
        longitude: -46.7207,
      );
      expect(pano, isNotNull);
      expect(pano!.panoId, 'pano-123');
      expect(pano.date, '2024-06');
      expect(pano.latitude, closeTo(-23.44836, 0.000001));

      final image = await service.fetchImage(
        panoId: pano.panoId,
        heading: 123.4,
      );
      expect(image, [1, 2, 3, 4]);
      expect(requests, hasLength(2));
      expect(requests.first.queryParameters['key'], 'test-key');
      expect(requests.last.queryParameters['pano'], 'pano-123');
      expect(requests.last.queryParameters['heading'], '123');
      expect(requests.last.queryParameters['size'], '640x360');
    });

    test('devolve null quando não há cobertura', () async {
      final service = StreetViewService(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({'status': 'ZERO_RESULTS'}),
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
        apiKey: 'test-key',
      );

      final pano = await service.fetchPano(latitude: 0, longitude: 0);
      expect(pano, isNull);
    });

    test('falha de forma explícita sem chave configurada', () async {
      final service = StreetViewService(
        client: MockClient((_) async => http.Response('', 200)),
        apiKey: '',
      );

      expect(
        () => service.fetchPano(latitude: -23.5, longitude: -46.6),
        throwsA(isA<StreetViewException>()),
      );
    });
  });
}

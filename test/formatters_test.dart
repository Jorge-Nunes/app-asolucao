import 'package:flutter_test/flutter_test.dart';
import 'package:traccar_manager/core/utils/formatters.dart';

void main() {
  group('offlineAge', () {
    test('descreve minutos, horas e dias no formato do aviso', () {
      final now = DateTime.now();

      expect(offlineAge(now.subtract(const Duration(seconds: 20))), 'agora');
      expect(
        offlineAge(now.subtract(const Duration(minutes: 12))),
        'há 12 min',
      );
      expect(offlineAge(now.subtract(const Duration(hours: 3))), 'há 3 h');
      expect(offlineAge(now.subtract(const Duration(days: 1))), 'há 1 dia');
      expect(offlineAge(now.subtract(const Duration(days: 3))), 'há 3 dias');
    });

    test('trata data futura como agora', () {
      expect(
        offlineAge(DateTime.now().add(const Duration(minutes: 5))),
        'agora',
      );
    });
  });
}

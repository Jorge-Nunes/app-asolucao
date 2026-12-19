import 'package:flutter_test/flutter_test.dart';
import 'package:traccar_manager/core/services/app_navigation_controller.dart';

void main() {
  final controller = AppNavigationController.instance;

  tearDown(controller.reset);

  group('alertas', () {
    test('abre a aba filtrada por veículo', () {
      controller.openAlerts(deviceId: 42);

      expect(controller.tab, AppNavigationController.alertsTab);
      expect(controller.alertsDeviceId, 42);
      expect(controller.alertsFilterRequest, 1);
    });

    test('limpa o filtro sem trocar de aba', () {
      controller.openAlerts(deviceId: 42);
      controller.clearAlertsDeviceFilter();

      expect(controller.tab, AppNavigationController.alertsTab);
      expect(controller.alertsDeviceId, isNull);
      expect(controller.alertsFilterRequest, 2);
    });

    test('não aceita contagem negativa de não lidos', () {
      controller.setAlertsUnread(3);
      expect(controller.alertsUnread, 3);

      controller.setAlertsUnread(-1);
      expect(controller.alertsUnread, 0);
    });
  });
}

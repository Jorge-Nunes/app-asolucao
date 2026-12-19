import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:traccar_manager/core/models/event.dart';
import 'package:traccar_manager/core/services/alerts_badge_service.dart';
import 'package:traccar_manager/core/services/app_navigation_controller.dart';

Event _event(int id, DateTime time, {String type = 'ignitionOn'}) {
  return Event(id: id, type: type, serverTime: time, deviceId: 1);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AlertsBadgeService.instance.reset();
  });

  tearDown(() => AppNavigationController.instance.reset());

  test('primeira execução não transforma o histórico em não lidos', () async {
    final now = DateTime.now();
    await AlertsBadgeService.instance.syncEvents([
      _event(1, now.subtract(const Duration(minutes: 5))),
      _event(2, now.subtract(const Duration(days: 2))),
    ]);

    expect(AppNavigationController.instance.alertsUnread, 0);
  });

  test('conta apenas eventos de ignição depois da última visita', () async {
    final now = DateTime.now();
    await AlertsBadgeService.instance.markSeen(
      at: now.subtract(const Duration(minutes: 10)),
    );

    await AlertsBadgeService.instance.syncEvents([
      _event(1, now.subtract(const Duration(minutes: 20))),
      _event(2, now.subtract(const Duration(minutes: 5))),
      _event(3, now.subtract(const Duration(minutes: 1))),
      _event(4, now.subtract(const Duration(minutes: 1)), type: 'deviceOnline'),
    ]);

    expect(AppNavigationController.instance.alertsUnread, 2);
  });

  test('marcar como visto zera a contagem', () async {
    final now = DateTime.now();
    await AlertsBadgeService.instance.markSeen(
      at: now.subtract(const Duration(minutes: 10)),
    );
    await AlertsBadgeService.instance.syncEvents([
      _event(1, now.subtract(const Duration(minutes: 1))),
    ]);
    expect(AppNavigationController.instance.alertsUnread, 1);

    await AlertsBadgeService.instance.markSeen(at: now);
    expect(AppNavigationController.instance.alertsUnread, 0);
  });
}

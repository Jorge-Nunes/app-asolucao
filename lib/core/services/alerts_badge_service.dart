import 'package:shared_preferences/shared_preferences.dart';
import 'package:traccar_manager/core/models/event.dart';
import 'package:traccar_manager/core/services/app_navigation_controller.dart';

/// Mantém a contagem de alertas de ignição ainda não vistos.
///
/// O marcador fica na aba Alertas. A última visita é persistida para que o
/// badge não reapareça a cada abertura do app e para que apenas eventos novos
/// sejam contados.
class AlertsBadgeService {
  AlertsBadgeService._();

  static final AlertsBadgeService instance = AlertsBadgeService._();

  static const _lastSeenKey = 'alerts.lastSeenAt';
  static const _ignitionTypes = {'ignitionOn', 'ignitionOff'};

  DateTime? _lastSeen;
  bool _initialized = false;
  Future<void>? _initializing;

  Future<void> initialize() {
    if (_initialized) return Future<void>.value();
    return _initializing ??= _initialize();
  }

  Future<void> _initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_lastSeenKey);
      final parsed = raw == null ? null : DateTime.tryParse(raw);
      if (parsed == null) {
        // Primeira execução: não transforma o histórico em notificações novas.
        final now = DateTime.now();
        await prefs.setString(_lastSeenKey, now.toIso8601String());
        _lastSeen = now;
      } else {
        _lastSeen = parsed;
      }
    } catch (_) {
      _lastSeen ??= DateTime.now();
    } finally {
      _initialized = true;
      _initializing = null;
    }
  }

  Future<void> syncEvents(Iterable<Event> events) async {
    await initialize();
    final lastSeen = _lastSeen;
    if (lastSeen == null) return;
    var unread = 0;
    for (final event in events) {
      if (!_ignitionTypes.contains(event.type)) continue;
      if (event.serverTime.isAfter(lastSeen)) unread++;
    }
    AppNavigationController.instance.setAlertsUnread(unread);
  }

  Future<void> markSeen({DateTime? at}) async {
    await initialize();
    final now = at ?? DateTime.now();
    if (at != null || _lastSeen == null || now.isAfter(_lastSeen!)) {
      _lastSeen = now;
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_lastSeenKey, now.toIso8601String());
      } catch (_) {
        // A contagem em memória continua válida nesta sessão.
      }
    }
    AppNavigationController.instance.setAlertsUnread(0);
  }

  Future<void> reset() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_lastSeenKey);
    } catch (_) {
      // Sem persistência disponível, zera apenas o estado em memória.
    }
    _lastSeen = null;
    _initialized = false;
    _initializing = null;
    AppNavigationController.instance.setAlertsUnread(0);
  }
}

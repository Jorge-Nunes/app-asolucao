import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:traccar_manager/core/services/traccar_api_service.dart';

/// Registra o Installation ID do Firebase no usuário do Traccar e cuida das
/// notificações de ignição.
///
/// O servidor Traccar entrega push somente para usuários que possuem o atributo
/// `notificationTokens`. Sem esse registro, o servidor não tem destino.
class PushNotificationService {
  PushNotificationService._();

  static final instance = PushNotificationService._();

  static const _channel = MethodChannel('traccar_manager/notifications');
  static const _prefFid = 'push.fid';

  final _api = TraccarApiService();
  final _messaging = FirebaseMessaging.instance;

  bool _initialized = false;
  bool _syncing = false;
  String? _fid;

  bool get _available => Firebase.apps.isNotEmpty;

  Future<void> initialize() async {
    if (_initialized || !_available) return;
    _initialized = true;

    try {
      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    } catch (_) {
      // iOS antigo ou plugin sem suporte; o Android não precisa desta chamada.
    }

    FirebaseMessaging.onMessage.listen(_onForegroundMessage);
    _messaging.onRegistered.listen((fid) {
      _fid = fid;
      unawaited(_persistFid(fid));
      unawaited(_saveTokenIfLoggedIn());
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      _fid ??= prefs.getString(_prefFid);
    } catch (_) {}
  }

  /// Deve ser chamado após o login, quando já existe sessão no Traccar.
  Future<void> syncToken() async {
    if (!_available || _syncing) return;
    await initialize();
    _syncing = true;
    try {
      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        debugPrint('[push] permissão de notificações negada');
        return;
      }

      final fid = await _ensureFid();
      if (fid == null || fid.isEmpty) {
        debugPrint('[push] Firebase Installation ID indisponível');
        return;
      }
      _fid = fid;
      await _persistFid(fid);
      await _saveToken(fid);
    } catch (error) {
      debugPrint('[push] falha ao preparar notificações: $error');
    } finally {
      _syncing = false;
    }
  }

  /// Remove o token do usuário antes do logout para não continuar recebendo
  /// notificações de uma conta que não está mais ativa no aparelho.
  Future<void> unregister() async {
    final fid = _fid;
    if (fid != null && fid.isNotEmpty && _api.hasSession) {
      try {
        await _api.unregisterNotificationToken(fid);
      } catch (error) {
        debugPrint('[push] falha ao remover token do Traccar: $error');
      }
    }
    _fid = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefFid);
    } catch (_) {}
  }

  Future<String?> _ensureFid() async {
    // O FID costuma ser estável entre aberturas. Re-registrar garante que a
    // instalação continua ativa e o listener atualiza o valor se ele mudar.
    if (_fid != null && _fid!.isNotEmpty) {
      try {
        await _messaging.register().timeout(const Duration(seconds: 8));
      } catch (_) {}
      return _fid;
    }

    final completer = Completer<String?>();
    final subscription = _messaging.onRegistered.listen((fid) {
      if (!completer.isCompleted) completer.complete(fid);
    });
    try {
      await _messaging.register();
      return await completer.future.timeout(const Duration(seconds: 12));
    } catch (_) {
      // Compatibilidade com versões do Firebase que ainda só expõem getToken.
      try {
        // ignore: deprecated_member_use
        return await _messaging.getToken();
      } catch (_) {
        return null;
      }
    } finally {
      await subscription.cancel();
    }
  }

  Future<void> _persistFid(String fid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefFid, fid);
    } catch (_) {}
  }

  Future<void> _saveTokenIfLoggedIn() async {
    final fid = _fid;
    if (fid == null || fid.isEmpty || !_api.hasSession) return;
    await _saveToken(fid);
  }

  Future<void> _saveToken(String fid) async {
    try {
      final saved = await _api.registerNotificationToken(fid);
      debugPrint(
        saved
            ? '[push] Installation ID registrado no Traccar'
            : '[push] Installation ID não confirmado pelo Traccar',
      );
    } catch (error) {
      debugPrint('[push] erro ao registrar Installation ID: $error');
    }
  }

  Future<void> _onForegroundMessage(RemoteMessage message) async {
    if (!_isIgnitionMessage(message)) return;

    final title = message.notification?.title?.trim();
    final body = message.notification?.body?.trim();
    final type = _eventType(message);
    final fallbackTitle =
        type == 'ignitionOff' ? 'Ignição desligada' : 'Ignição ligada';
    try {
      await _channel.invokeMethod('show', {
        'title': title?.isNotEmpty == true ? title : fallbackTitle,
        'body':
            body?.isNotEmpty == true
                ? body
                : 'Notificação de ignição do veículo',
      });
    } catch (_) {
      // Sem canal nativo (por exemplo iOS); a notificação do sistema ainda
      // aparece quando o app está em segundo plano.
    }
  }

  bool _isIgnitionMessage(RemoteMessage message) {
    final type = _eventType(message);
    if (type == 'ignitionOn' || type == 'ignitionOff') return true;

    final text =
        '${message.notification?.title ?? ''} '
                '${message.notification?.body ?? ''}'
            .toLowerCase();
    return text.contains('ignição') || text.contains('ignition');
  }

  String? _eventType(RemoteMessage message) {
    final raw = message.data['event'];
    if (raw is String && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          final type = decoded['type'];
          if (type is String && type.isNotEmpty) return type;
        }
      } catch (_) {}
    }
    final type = message.data['type'];
    return type is String && type.isNotEmpty ? type : null;
  }
}

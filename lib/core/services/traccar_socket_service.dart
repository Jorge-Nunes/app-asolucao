import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:traccar_manager/core/models/device.dart';
import 'package:traccar_manager/core/models/event.dart';
import 'package:traccar_manager/core/models/position.dart';
import 'package:traccar_manager/core/services/traccar_api_service.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

enum SocketStatus { disconnected, connecting, connected, reconnecting, error }

class TraccarSocketService {
  static final TraccarSocketService _instance =
      TraccarSocketService._internal();
  factory TraccarSocketService() => _instance;
  TraccarSocketService._internal();

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _reconnectTimer;
  bool _manuallyClosed = true;
  bool _connecting = false;
  int _reconnectAttempt = 0;

  final ValueNotifier<SocketStatus> status = ValueNotifier<SocketStatus>(
    SocketStatus.disconnected,
  );
  final ValueNotifier<String?> lastError = ValueNotifier<String?>(null);

  final _positionsController = StreamController<List<Position>>.broadcast();
  final _devicesController = StreamController<List<Device>>.broadcast();
  final _eventsController = StreamController<List<Event>>.broadcast();

  Stream<List<Position>> get positionsStream => _positionsController.stream;
  Stream<List<Device>> get devicesStream => _devicesController.stream;
  Stream<List<Event>> get eventsStream => _eventsController.stream;
  bool get isConnected => status.value == SocketStatus.connected;

  Future<void> connect() async {
    if (_connecting) return;
    _manuallyClosed = false;
    _reconnectTimer?.cancel();
    final api = TraccarApiService();

    final cookie = api.sessionCookie;
    if (cookie == null || cookie.isEmpty) {
      _setStatus(
        SocketStatus.error,
        'Sessão não autenticada. Entre novamente para receber atualizações ao vivo.',
      );
      return;
    }

    _connecting = true;
    _setStatus(
      _reconnectAttempt == 0
          ? SocketStatus.connecting
          : SocketStatus.reconnecting,
    );

    final wsUrl = api.baseUrl
        .replaceFirst('https://', 'wss://')
        .replaceFirst('http://', 'ws://');
    final uri = Uri.parse('$wsUrl/api/socket');

    try {
      final channel = IOWebSocketChannel.connect(
        uri,
        headers: {'Cookie': cookie},
        pingInterval: const Duration(seconds: 25),
        connectTimeout: const Duration(seconds: 12),
      );
      await channel.ready;

      if (_manuallyClosed) {
        await channel.sink.close();
        _connecting = false;
        return;
      }

      _channel = channel;
      _reconnectAttempt = 0;
      _setStatus(SocketStatus.connected);

      _subscription = channel.stream.listen(
        _handleMessage,
        onError: (Object error) {
          _handleDisconnect(
            'A conexão ao vivo foi interrompida. Reconectando…',
          );
        },
        onDone: () {
          _handleDisconnect(
            'A conexão ao vivo foi encerrada pelo servidor. Reconectando…',
          );
        },
        cancelOnError: true,
      );
    } catch (error) {
      if (_channel != null) {
        try {
          await _channel!.sink.close();
        } catch (_) {}
        _channel = null;
      }
      _setStatus(
        SocketStatus.error,
        'Não foi possível abrir o canal ao vivo: $error',
      );
      _scheduleReconnect();
    } finally {
      _connecting = false;
    }
  }

  void _handleDisconnect(String message) {
    _subscription?.cancel();
    _subscription = null;
    _channel = null;
    if (_manuallyClosed) return;
    _setStatus(SocketStatus.reconnecting, message);
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (_manuallyClosed) return;
    _reconnectTimer?.cancel();
    final seconds = switch (_reconnectAttempt) {
      0 => 4,
      1 => 8,
      2 => 15,
      _ => 30,
    };
    if (_reconnectAttempt < 10) _reconnectAttempt++;
    _reconnectTimer = Timer(Duration(seconds: seconds), connect);
  }

  void _setStatus(SocketStatus value, [String? error]) {
    status.value = value;
    lastError.value = error;
  }

  void _handleMessage(dynamic data) {
    try {
      final decoded = jsonDecode(data is String ? data : utf8.decode(data));
      if (decoded is! Map<String, dynamic>) return;

      final positions = decoded['positions'];
      if (positions is List) {
        final parsed =
            positions
                .whereType<Map<String, dynamic>>()
                .map(Position.fromJson)
                .toList();
        if (parsed.isNotEmpty) _positionsController.add(parsed);
      }

      final devices = decoded['devices'];
      if (devices is List) {
        final parsed =
            devices
                .whereType<Map<String, dynamic>>()
                .map(Device.fromJson)
                .toList();
        if (parsed.isNotEmpty) _devicesController.add(parsed);
      }

      final events = decoded['events'];
      if (events is List) {
        final parsed =
            events
                .whereType<Map<String, dynamic>>()
                .map(Event.fromJson)
                .toList();
        if (parsed.isNotEmpty) _eventsController.add(parsed);
      }
    } catch (_) {
      // Mensagens desconhecidas são ignoradas sem derrubar o canal.
    }
  }

  Future<void> disconnect() async {
    _manuallyClosed = true;
    _reconnectTimer?.cancel();
    _subscription?.cancel();
    _subscription = null;
    try {
      await _channel?.sink.close();
    } catch (_) {}
    _channel = null;
    _reconnectAttempt = 0;
    _setStatus(SocketStatus.disconnected);
  }
}

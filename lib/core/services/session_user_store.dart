import 'package:flutter/foundation.dart';
import 'package:traccar_manager/core/models/user_profile.dart';
import 'package:traccar_manager/core/services/traccar_api_service.dart';

/// Store do usuário autenticado.
///
/// Mantém o perfil em memória para que Painel e Perfil compartilhem nome e
/// avatar. O avatar mora em `attributes.avatar` no Traccar, então sincroniza
/// entre aparelhos.
class SessionUserStore extends ChangeNotifier {
  SessionUserStore._();

  static final SessionUserStore instance = SessionUserStore._();

  final _api = TraccarApiService();

  UserProfile? _profile;
  bool _loading = false;
  String? _error;
  Future<void>? _loadFuture;
  int _generation = 0;

  UserProfile? get profile => _profile;
  bool get loading => _loading;
  String? get error => _error;

  /// Carrega o perfil apenas se ainda não houver cache.
  Future<void> ensureLoaded({bool force = false}) {
    if (!force && _profile != null) return Future.value();
    return load();
  }

  Future<void> load() {
    final inFlight = _loadFuture;
    if (inFlight != null) return inFlight;
    final future = _performLoad();
    _loadFuture = future;
    future.whenComplete(() {
      if (identical(_loadFuture, future)) _loadFuture = null;
    });
    return future;
  }

  Future<void> _performLoad() async {
    final generation = _generation;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final json = await _api.getSessionUser();
      if (generation != _generation) return;
      _profile = UserProfile.fromJson(json);
      _error = null;
    } on TraccarApiException catch (error) {
      if (generation != _generation) return;
      _error = error.message;
    } catch (_) {
      if (generation != _generation) return;
      _error = 'Não foi possível carregar seu perfil.';
    } finally {
      if (generation == _generation) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  /// Salva nome, telefone e avatar na conta Traccar.
  Future<void> update({
    required String name,
    required String phone,
    String? avatarId,
  }) async {
    if (_profile?.readonly == true) {
      throw const TraccarApiException('Sua conta é somente leitura.');
    }
    final updated = await _api.updateSessionUser(
      name: name,
      phone: phone,
      avatarId: avatarId,
    );
    _profile = UserProfile.fromJson(updated);
    _error = null;
    notifyListeners();
  }

  void clear() {
    _generation++;
    _profile = null;
    _error = null;
    _loading = false;
    _loadFuture = null;
    notifyListeners();
  }
}

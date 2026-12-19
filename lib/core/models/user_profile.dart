/// Dados do usuário autenticado no Traccar.
///
/// O avatar é guardado em `attributes.avatar` para sincronizar entre
/// aparelhos sem exigir mudanças no servidor.
class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    this.readonly = false,
    this.attributes = const {},
  });

  final int id;
  final String name;
  final String email;
  final String phone;
  final bool readonly;
  final Map<String, dynamic> attributes;

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['name'] as String?)?.trim() ?? '',
      email: (json['email'] as String?)?.trim() ?? '',
      phone: (json['phone'] as String?)?.trim() ?? '',
      readonly: json['readonly'] as bool? ?? false,
      attributes:
          json['attributes'] is Map
              ? (json['attributes'] as Map).map(
                (key, value) => MapEntry('$key', value),
              )
              : const {},
    );
  }

  /// Id da caricatura escolhida, quando existir.
  String? get avatarId {
    final value = attributes['avatar'];
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// Nome exibido, com fallback para a parte antes do @ do e-mail.
  String get displayName {
    if (name.isNotEmpty) return name;
    if (email.contains('@')) {
      final local = email.split('@').first;
      if (local.isNotEmpty) return local;
    }
    return 'Motorista';
  }

  String get firstName {
    final parts = displayName.split(RegExp(r'\s+'));
    return parts.isEmpty ? displayName : parts.first;
  }

  /// Iniciais para o avatar de fallback (até duas letras).
  static String initialsFor(String value) {
    final parts =
        value
            .trim()
            .split(RegExp(r'\s+'))
            .where((part) => part.isNotEmpty)
            .toList();
    if (parts.isEmpty) return '';
    if (parts.length == 1) return _firstLetter(parts.first);
    return '${_firstLetter(parts.first)}${_firstLetter(parts.last)}';
  }

  String get initials => initialsFor(displayName);

  static String _firstLetter(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return '';
    return String.fromCharCode(trimmed.runes.first).toUpperCase();
  }
}

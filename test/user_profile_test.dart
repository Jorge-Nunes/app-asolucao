import 'package:flutter_test/flutter_test.dart';
import 'package:traccar_manager/core/models/user_profile.dart';

void main() {
  group('UserProfile', () {
    test('lê o avatar e os dados do usuário da sessão', () {
      final profile = UserProfile.fromJson({
        'id': 7,
        'name': '  Jorge Almeida ',
        'email': 'jorge@asolucao.com.br',
        'phone': '+55 34 99999-0000',
        'readonly': false,
        'attributes': {
          'avatar': 'avatar_03',
          'notificationTokens': ['abc'],
        },
      });

      expect(profile.id, 7);
      expect(profile.name, 'Jorge Almeida');
      expect(profile.displayName, 'Jorge Almeida');
      expect(profile.firstName, 'Jorge');
      expect(profile.avatarId, 'avatar_03');
      expect(profile.phone, '+55 34 99999-0000');
      expect(profile.initials, 'JA');
    });

    test('usa o e-mail como fallback de nome', () {
      final profile = UserProfile.fromJson({
        'id': 8,
        'name': '',
        'email': 'motorista@empresa.com',
      });

      expect(profile.displayName, 'motorista');
      expect(profile.initials, 'M');
    });

    test('avatar vazio vira nulo', () {
      final profile = UserProfile.fromJson({
        'id': 9,
        'name': 'Ana',
        'attributes': {'avatar': '  '},
      });

      expect(profile.avatarId, isNull);
    });

    test('iniciais toleram nome vazio e uma palavra', () {
      expect(UserProfile.initialsFor(''), '');
      expect(UserProfile.initialsFor('   '), '');
      expect(UserProfile.initialsFor('Ana'), 'A');
      expect(UserProfile.initialsFor('Ana Maria Souza'), 'AS');
    });
  });
}

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:traccar_manager/core/theme/avatar_catalog.dart';

void main() {
  group('AvatarCatalog', () {
    test('tem 12 caricaturas com ids únicos', () {
      expect(AvatarCatalog.options, hasLength(12));
      expect(
        AvatarCatalog.options.map((option) => option.id).toSet(),
        hasLength(12),
      );
    });

    test('todos os assets existem no projeto', () {
      for (final option in AvatarCatalog.options) {
        expect(
          File(option.asset).existsSync(),
          isTrue,
          reason: 'Asset ausente: ${option.asset}',
        );
      }
    });

    test('resolve ids válidos e ignora inválidos', () {
      expect(AvatarCatalog.assetFor('avatar_01'), contains('avatar_01'));
      expect(AvatarCatalog.assetFor('avatar_99'), isNull);
      expect(AvatarCatalog.assetFor(null), isNull);
      expect(AvatarCatalog.contains('avatar_12'), isTrue);
      expect(AvatarCatalog.contains(''), isFalse);
    });
  });
}

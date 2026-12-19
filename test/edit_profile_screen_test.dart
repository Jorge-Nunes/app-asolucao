import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:traccar_manager/core/models/user_profile.dart';
import 'package:traccar_manager/core/theme/app_theme.dart';
import 'package:traccar_manager/features/profile/edit_profile_screen.dart';

const _profile = UserProfile(
  id: 1,
  name: 'Jorge Almeida',
  email: 'jorge@asolucao.com.br',
  phone: '+55 34 99999-0000',
  attributes: {'avatar': 'avatar_03'},
);

Future<void> _pump(WidgetTester tester, Size size) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.darkTheme,
      home: const EditProfileScreen(profile: _profile),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('exibe dados, caricaturas e salvar em tela estreita', (
    tester,
  ) async {
    await _pump(tester, const Size(360, 800));

    expect(find.text('Editar perfil'), findsOneWidget);
    expect(find.text('Salvar alterações'), findsOneWidget);
    expect(find.text('Usar as iniciais do meu nome'), findsOneWidget);
    expect(find.text('Jorge Almeida'), findsOneWidget); // campo de nome
    expect(tester.takeException(), isNull);
  });

  testWidgets('permite escolher outra caricatura e voltar para iniciais', (
    tester,
  ) async {
    await _pump(tester, const Size(411, 914));

    await tester.tap(find.text('05'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Usar as iniciais do meu nome'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}

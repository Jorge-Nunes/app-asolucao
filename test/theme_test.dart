import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:traccar_manager/core/theme/app_theme.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/theme_controller.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('tema claro', () {
    test('usa superfícies claras e texto escuro', () {
      final tokens = AppTokens.fromConfig(brightness: Brightness.light);

      expect(tokens.isLight, isTrue);
      expect(tokens.background.computeLuminance(), greaterThan(0.7));
      expect(tokens.text.computeLuminance(), lessThan(0.1));
      expect(_contrast(tokens.text, tokens.background), greaterThan(7));
      expect(
        _contrast(tokens.textSecondary, tokens.background),
        greaterThan(4.5),
      );
      expect(_contrast(tokens.brand, tokens.background), greaterThan(4.5));
      expect(
        _contrast(tokens.textTertiary, tokens.background),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(tokens.textTertiary, tokens.surface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(
          tokens.warning,
          Color.alphaBlend(
            tokens.warning.withValues(alpha: 0.10),
            tokens.surface,
          ),
        ),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('o tema escuro mantém o texto terciário legível', () {
      final tokens = AppTokens.fromConfig(brightness: Brightness.dark);

      expect(
        _contrast(tokens.textTertiary, tokens.raised),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('o botão de marca mantém texto legível', () {
      final tokens = AppTokens.fromConfig(brightness: Brightness.light);

      expect(_contrast(tokens.onBrand, tokens.brandFill), greaterThan(4.5));
    });

    test('os temas refletem o brilho correto', () {
      expect(AppTheme.lightTheme.brightness, Brightness.light);
      expect(AppTheme.darkTheme.brightness, Brightness.dark);
      expect(AppTheme.lightTheme.extension<AppTokens>()?.isLight, isTrue);
      expect(AppTheme.darkTheme.extension<AppTokens>()?.isLight, isFalse);
    });
  });

  group('preferência de tema', () {
    test('carrega e persiste a escolha', () async {
      SharedPreferences.setMockInitialValues({'appearance.theme': 'light'});

      await AppThemeController.instance.load();
      expect(AppThemeController.instance.mode, ThemeMode.light);

      await AppThemeController.instance.setMode(ThemeMode.system);
      expect(AppThemeController.instance.mode, ThemeMode.system);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('appearance.theme'), 'system');
    });
  });
}

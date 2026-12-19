import 'package:flutter/material.dart';

/// Três papéis tipográficos:
/// - Serif: títulos editoriais e números de marca.
/// - Sans: toda a interface e o corpo de texto.
/// - Mono: telemetria e dados que precisam alinhar.
class AppType {
  AppType._();

  static const String sans = 'InstrumentSans';
  static const String serif = 'InstrumentSerif';
  static const String mono = 'JetBrainsMono';

  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  static TextTheme textTheme() {
    return const TextTheme(
      displayLarge: TextStyle(
        fontFamily: serif,
        fontSize: 40,
        height: 1.08,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.8,
      ),
      displayMedium: TextStyle(
        fontFamily: serif,
        fontSize: 34,
        height: 1.1,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.6,
      ),
      displaySmall: TextStyle(
        fontFamily: serif,
        fontSize: 28,
        height: 1.12,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.4,
      ),
      headlineLarge: TextStyle(
        fontFamily: sans,
        fontSize: 24,
        height: 1.2,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.4,
      ),
      headlineMedium: TextStyle(
        fontFamily: sans,
        fontSize: 21,
        height: 1.22,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
      ),
      headlineSmall: TextStyle(
        fontFamily: sans,
        fontSize: 18,
        height: 1.25,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
      ),
      titleLarge: TextStyle(
        fontFamily: sans,
        fontSize: 17,
        height: 1.28,
        fontWeight: FontWeight.w600,
      ),
      titleMedium: TextStyle(
        fontFamily: sans,
        fontSize: 15,
        height: 1.3,
        fontWeight: FontWeight.w600,
      ),
      titleSmall: TextStyle(
        fontFamily: sans,
        fontSize: 13,
        height: 1.35,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: TextStyle(
        fontFamily: sans,
        fontSize: 15,
        height: 1.45,
        fontWeight: FontWeight.w400,
      ),
      bodyMedium: TextStyle(
        fontFamily: sans,
        fontSize: 13,
        height: 1.4,
        fontWeight: FontWeight.w400,
      ),
      bodySmall: TextStyle(
        fontFamily: sans,
        fontSize: 12,
        height: 1.35,
        fontWeight: FontWeight.w400,
      ),
      labelLarge: TextStyle(
        fontFamily: sans,
        fontSize: 14,
        height: 1.25,
        fontWeight: FontWeight.w600,
      ),
      labelMedium: TextStyle(
        fontFamily: sans,
        fontSize: 12,
        height: 1.3,
        fontWeight: FontWeight.w600,
      ),
      labelSmall: TextStyle(
        fontFamily: sans,
        fontSize: 11,
        height: 1.3,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.9,
      ),
    );
  }

  /// Números grandes de instrumento (velocidade, contagens).
  static const TextStyle dataHero = TextStyle(
    fontFamily: mono,
    fontSize: 34,
    height: 1.05,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.8,
    fontFeatures: tabular,
  );

  static const TextStyle dataLarge = TextStyle(
    fontFamily: mono,
    fontSize: 24,
    height: 1.1,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.4,
    fontFeatures: tabular,
  );

  static const TextStyle dataMedium = TextStyle(
    fontFamily: mono,
    fontSize: 17,
    height: 1.2,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.2,
    fontFeatures: tabular,
  );

  static const TextStyle dataSmall = TextStyle(
    fontFamily: mono,
    fontSize: 12,
    height: 1.3,
    fontWeight: FontWeight.w500,
    fontFeatures: tabular,
  );

  /// Rótulo curto de seção, usado com parcimônia.
  static const TextStyle eyebrow = TextStyle(
    fontFamily: sans,
    fontSize: 11,
    height: 1.3,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.1,
  );
}

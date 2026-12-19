import 'package:flutter/material.dart';
import 'package:traccar_manager/config/app_config.dart';

/// Escala de espaçamento em múltiplos de 4.
class AppSpace {
  AppSpace._();

  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double huge = 40;

  /// Margem horizontal padrão das telas.
  static const double screen = 20;

  /// Respiro entre blocos de conteúdo.
  static const double section = 28;
}

class AppRadius {
  AppRadius._();

  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 28;
  static const double pill = 999;
}

/// Tokens semânticos do design system.
///
/// As superfícies e os estados derivam da configuração da marca, então o
/// mesmo sistema funciona para qualquer cliente white-label.
@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    required this.background,
    required this.surface,
    required this.raised,
    required this.overlay,
    required this.hairline,
    required this.text,
    required this.textSecondary,
    required this.textTertiary,
    required this.brand,
    required this.onBrand,
    required this.brandSoft,
    required this.brandFill,
    required this.brandDeep,
    required this.moving,
    required this.movingSoft,
    required this.warning,
    required this.warningSoft,
    required this.critical,
    required this.criticalSoft,
    required this.info,
    required this.infoSoft,
    required this.shadow,
    required this.glow,
    required this.scrim,
  });

  final Color background;
  final Color surface;
  final Color raised;
  final Color overlay;
  final Color hairline;
  final Color text;
  final Color textSecondary;
  final Color textTertiary;

  final Color brand;
  final Color onBrand;
  final Color brandSoft;
  final Color brandFill;
  final Color brandDeep;

  final Color moving;
  final Color movingSoft;
  final Color warning;
  final Color warningSoft;
  final Color critical;
  final Color criticalSoft;
  final Color info;
  final Color infoSoft;

  final Color shadow;
  final Color glow;
  final Color scrim;

  bool get isLight => text.computeLuminance() < 0.5;

  static AppTokens of(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>();
    assert(tokens != null, 'AppTokens ausente no ThemeData.');
    return tokens!;
  }

  factory AppTokens.fromConfig({Brightness brightness = Brightness.dark}) {
    final brand = AppConfig.primaryColor;
    final background =
        brightness == Brightness.light
            ? const Color(0xFFF4F0E6)
            : AppConfig.darkBackground;
    final surface =
        brightness == Brightness.light
            ? const Color(0xFFFAF7EF)
            : AppConfig.surfaceColor;
    final raised =
        brightness == Brightness.light ? Colors.white : AppConfig.cardColor;
    final textSecondary =
        brightness == Brightness.light
            ? const Color(0xFF625D51)
            : AppConfig.textSecondary;
    final hairline =
        brightness == Brightness.light
            ? const Color(0xFFDCD4C2)
            : AppConfig.borderColor;
    final text =
        brightness == Brightness.light
            ? const Color(0xFF17150F)
            : AppConfig.textPrimary;
    final brandHsl = HSLColor.fromColor(brand);
    final brandFill =
        brandHsl
            .withSaturation((brandHsl.saturation * 0.82).clamp(0.0, 1.0))
            .withLightness((brandHsl.lightness * 0.94).clamp(0.0, 1.0))
            .toColor();
    final brandDeep =
        brandHsl
            .withSaturation((brandHsl.saturation * 0.72).clamp(0.0, 1.0))
            .withLightness((brandHsl.lightness * 0.86).clamp(0.0, 1.0))
            .toColor();
    final isLight = brightness == Brightness.light;
    final brandInk = isLight ? _accessibleBrandInk(brand, background) : brand;
    final moving = isLight ? const Color(0xFF0B7A43) : AppConfig.accentGreen;
    final warning = isLight ? const Color(0xFF855400) : AppConfig.accentOrange;
    final critical = isLight ? const Color(0xFFB52F28) : AppConfig.accentRed;
    final info = isLight ? const Color(0xFF2B5CAA) : AppConfig.secondaryColor;

    return AppTokens(
      background: background,
      surface: surface,
      raised: raised,
      overlay: surface.withValues(alpha: 0.94),
      hairline: hairline,
      text: text,
      textSecondary: textSecondary,
      textTertiary:
          Color.lerp(textSecondary, background, isLight ? 0.10 : 0.20)!,
      brand: brandInk,
      onBrand:
          brandFill.computeLuminance() > 0.46
              ? const Color(0xFF0A0A08)
              : Colors.white,
      brandSoft: brand.withValues(alpha: isLight ? 0.20 : 0.10),
      brandFill: brandFill,
      brandDeep: brandDeep,
      moving: moving,
      movingSoft: moving.withValues(alpha: isLight ? 0.12 : 0.14),
      warning: warning,
      warningSoft: warning.withValues(alpha: isLight ? 0.12 : 0.14),
      critical: critical,
      criticalSoft: critical.withValues(alpha: isLight ? 0.12 : 0.14),
      info: info,
      infoSoft: info.withValues(alpha: isLight ? 0.12 : 0.14),
      shadow: Colors.black.withValues(alpha: isLight ? 0.12 : 0.42),
      glow: brand.withValues(alpha: isLight ? 0.16 : 0.10),
      scrim: isLight ? const Color(0xCCF4F0E6) : const Color(0xCC0A0A08),
    );
  }

  /// Superfície com brilho interno sutil, para cartões e sheets.
  BoxDecoration decoration({
    double radius = AppRadius.lg,
    bool border = false,
    bool raised = false,
    Color? color,
    Color? borderColor,
  }) {
    final base = color ?? (raised ? this.raised : surface);
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      border: border ? Border.all(color: borderColor ?? hairline) : null,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(base, Colors.white, isLight ? 0.55 : 0.035)!,
          base,
          Color.lerp(base, Colors.black, isLight ? 0.035 : 0.08)!,
        ],
        stops: const [0, 0.55, 1],
      ),
      boxShadow:
          raised
              ? [
                BoxShadow(
                  color: shadow,
                  blurRadius: 32,
                  offset: const Offset(0, 16),
                ),
              ]
              : null,
    );
  }

  @override
  AppTokens copyWith({
    Color? background,
    Color? surface,
    Color? raised,
    Color? overlay,
    Color? hairline,
    Color? text,
    Color? textSecondary,
    Color? textTertiary,
    Color? brand,
    Color? onBrand,
    Color? brandSoft,
    Color? brandFill,
    Color? brandDeep,
    Color? moving,
    Color? movingSoft,
    Color? warning,
    Color? warningSoft,
    Color? critical,
    Color? criticalSoft,
    Color? info,
    Color? infoSoft,
    Color? shadow,
    Color? glow,
    Color? scrim,
  }) {
    return AppTokens(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      raised: raised ?? this.raised,
      overlay: overlay ?? this.overlay,
      hairline: hairline ?? this.hairline,
      text: text ?? this.text,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      brand: brand ?? this.brand,
      onBrand: onBrand ?? this.onBrand,
      brandSoft: brandSoft ?? this.brandSoft,
      brandFill: brandFill ?? this.brandFill,
      brandDeep: brandDeep ?? this.brandDeep,
      moving: moving ?? this.moving,
      movingSoft: movingSoft ?? this.movingSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      critical: critical ?? this.critical,
      criticalSoft: criticalSoft ?? this.criticalSoft,
      info: info ?? this.info,
      infoSoft: infoSoft ?? this.infoSoft,
      shadow: shadow ?? this.shadow,
      glow: glow ?? this.glow,
      scrim: scrim ?? this.scrim,
    );
  }

  @override
  AppTokens lerp(ThemeExtension<AppTokens>? other, double t) {
    if (other is! AppTokens) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppTokens(
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      raised: mix(raised, other.raised),
      overlay: mix(overlay, other.overlay),
      hairline: mix(hairline, other.hairline),
      text: mix(text, other.text),
      textSecondary: mix(textSecondary, other.textSecondary),
      textTertiary: mix(textTertiary, other.textTertiary),
      brand: mix(brand, other.brand),
      onBrand: mix(onBrand, other.onBrand),
      brandSoft: mix(brandSoft, other.brandSoft),
      brandFill: mix(brandFill, other.brandFill),
      brandDeep: mix(brandDeep, other.brandDeep),
      moving: mix(moving, other.moving),
      movingSoft: mix(movingSoft, other.movingSoft),
      warning: mix(warning, other.warning),
      warningSoft: mix(warningSoft, other.warningSoft),
      critical: mix(critical, other.critical),
      criticalSoft: mix(criticalSoft, other.criticalSoft),
      info: mix(info, other.info),
      infoSoft: mix(infoSoft, other.infoSoft),
      shadow: mix(shadow, other.shadow),
      glow: mix(glow, other.glow),
      scrim: mix(scrim, other.scrim),
    );
  }
}

/// Escurece a cor da marca até ela ter contraste de texto sobre a superfície.
///
/// Mantém o matiz original (amarelo, ciano, azul etc.) em vez de fixar uma cor,
/// então o tema claro funciona em qualquer marca white-label.
Color _accessibleBrandInk(Color brand, Color background) {
  var candidate = brand;
  var amount = 0.0;
  while (_contrastRatio(candidate, background) < 4.5 && amount < 0.85) {
    amount += 0.05;
    candidate = Color.lerp(brand, Colors.black, amount)!;
  }
  return candidate;
}

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

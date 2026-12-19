import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Um único vocabulário de movimento para o app inteiro.
class AppMotion {
  AppMotion._();

  static const Duration press = Duration(milliseconds: 120);
  static const Duration fast = Duration(milliseconds: 180);
  static const Duration medium = Duration(milliseconds: 240);
  static const Duration page = Duration(milliseconds: 320);
  static const Duration sheet = Duration(milliseconds: 380);
  static const Duration data = Duration(milliseconds: 450);
  static const Duration route = Duration(milliseconds: 900);
  static const Duration stagger = Duration(milliseconds: 40);
  static const Duration pulse = Duration(milliseconds: 2200);

  static const Curve easeOut = Cubic(0.23, 1, 0.32, 1);
  static const Curve easeInOut = Cubic(0.77, 0, 0.175, 1);
  static const Curve drawer = Cubic(0.32, 0.72, 0, 1);

  static const SpringDescription spring = SpringDescription(
    mass: 1,
    stiffness: 260,
    damping: 30,
  );

  static bool reduced(BuildContext context) =>
      MediaQuery.of(context).disableAnimations;

  /// Zera o movimento quando o sistema pede menos animação, mantendo o
  /// feedback de opacidade/cor.
  static Duration maybe(BuildContext context, Duration duration) =>
      reduced(context) ? Duration.zero : duration;

  static Curve curve(BuildContext context, [Curve curve = easeOut]) =>
      reduced(context) ? Curves.linear : curve;
}

class AppHaptics {
  AppHaptics._();

  /// Seleção: abas, filtros, chips.
  static Future<void> select() => HapticFeedback.selectionClick();

  /// Ação comum: abrir sheet, tocar em cartão, copiar.
  static Future<void> tap() => HapticFeedback.lightImpact();

  /// Confirmação: bloqueio enviado, comando concluído.
  static Future<void> success() => HapticFeedback.mediumImpact();

  /// Erro ou ação destrutiva.
  static Future<void> warning() => HapticFeedback.heavyImpact();
}

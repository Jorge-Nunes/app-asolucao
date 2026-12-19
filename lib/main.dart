import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:traccar_manager/config/app_config.dart';
import 'package:traccar_manager/core/services/push_notification_service.dart';
import 'package:traccar_manager/core/theme/app_theme.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/theme_controller.dart';
import 'package:traccar_manager/features/splash/splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Preferência de tema antes do primeiro frame para evitar flash de cor.
  await AppThemeController.instance.load();

  // Inicialização segura do Firebase (não impede o app de rodar caso o novo cliente ainda não tenha configurado)
  try {
    await Firebase.initializeApp();
    unawaited(PushNotificationService.instance.initialize());
  } catch (e) {
    debugPrint('Firebase não configurado ou ignorado: $e');
  }

  // Estilo da barra de status e navegação do sistema
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final initialTokens = AppTokens.fromConfig(
    brightness:
        AppThemeController.instance.isLight
            ? Brightness.light
            : Brightness.dark,
  );
  SystemChrome.setSystemUIOverlayStyle(AppTheme.overlayStyle(initialTokens));

  runApp(const MainApp());
}

final GlobalKey<ScaffoldMessengerState> messengerKey =
    GlobalKey<ScaffoldMessengerState>();
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppThemeController.instance,
      builder: (context, _) {
        return MaterialApp(
          title: AppConfig.appName,
          debugShowCheckedModeBanner: false,
          navigatorKey: navigatorKey,
          scaffoldMessengerKey: messengerKey,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: AppThemeController.instance.mode,
          themeAnimationDuration: const Duration(milliseconds: 260),
          themeAnimationCurve: Curves.easeOut,
          builder: (context, child) {
            final tokens = AppTokens.of(context);
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: AppTheme.overlayStyle(tokens),
              child: child ?? const SizedBox.shrink(),
            );
          },
          locale: const Locale('pt', 'BR'),
          supportedLocales: const [Locale('pt', 'BR'), Locale('en', 'US')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const SplashScreen(),
        );
      },
    );
  }
}

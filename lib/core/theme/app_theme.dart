import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:traccar_manager/core/theme/app_tokens.dart';
import 'package:traccar_manager/core/theme/app_type.dart';

class AppTheme {
  static const String fontFamily = AppType.sans;

  static ThemeData get darkTheme => _build(Brightness.dark);
  static ThemeData get lightTheme => _build(Brightness.light);

  /// Estilo das barras do sistema de acordo com o tema ativo.
  static SystemUiOverlayStyle overlayStyle(AppTokens tokens) {
    final isLight = tokens.isLight;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
      statusBarBrightness: isLight ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: tokens.background,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness:
          isLight ? Brightness.dark : Brightness.light,
      systemNavigationBarContrastEnforced: false,
    );
  }

  static ThemeData _build(Brightness brightness) {
    final tokens = AppTokens.fromConfig(brightness: brightness);
    final textTheme = AppType.textTheme().apply(
      bodyColor: tokens.text,
      displayColor: tokens.text,
    );

    final scheme = ColorScheme(
      brightness: brightness,
      primary: tokens.brand,
      onPrimary: brightness == Brightness.light ? Colors.white : tokens.onBrand,
      primaryContainer: tokens.brandSoft,
      onPrimaryContainer: tokens.brand,
      secondary: tokens.info,
      onSecondary:
          brightness == Brightness.light ? Colors.white : tokens.background,
      surface: tokens.surface,
      onSurface: tokens.text,
      surfaceContainerHighest: tokens.raised,
      outline: tokens.hairline,
      error: tokens.critical,
      onError: Colors.white,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: fontFamily,
      colorScheme: scheme,
      scaffoldBackgroundColor: tokens.background,
      canvasColor: tokens.background,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      textTheme: textTheme,
      extensions: [tokens],
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );

    return base.copyWith(
      primaryTextTheme: textTheme,
      iconTheme: IconThemeData(color: tokens.text),
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: tokens.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
        iconTheme: IconThemeData(color: tokens.text),
      ),
      cardTheme: CardThemeData(
        color: tokens.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: tokens.hairline),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: tokens.hairline,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpace.md,
          vertical: 17,
        ),
        prefixIconColor: tokens.textSecondary,
        suffixIconColor: tokens.textSecondary,
        hintStyle: textTheme.bodyMedium?.copyWith(color: tokens.textTertiary),
        labelStyle: textTheme.bodyMedium?.copyWith(color: tokens.textSecondary),
        floatingLabelStyle: textTheme.labelMedium?.copyWith(
          color: tokens.brand,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: tokens.hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: tokens.hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: tokens.brand, width: 1.3),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: tokens.critical),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: tokens.critical, width: 1.3),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: tokens.brandFill,
          foregroundColor: tokens.onBrand,
          disabledBackgroundColor: tokens.raised,
          disabledForegroundColor: tokens.textTertiary,
          elevation: 0,
          minimumSize: const Size.fromHeight(54),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.lg,
            vertical: 16,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: textTheme.labelLarge?.copyWith(
            color: tokens.onBrand,
            letterSpacing: 0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: tokens.text,
          minimumSize: const Size.fromHeight(52),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.lg,
            vertical: 14,
          ),
          side: BorderSide(color: tokens.hairline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: tokens.brand,
          minimumSize: const Size(44, 44),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
          textStyle: textTheme.labelLarge?.copyWith(color: tokens.brand),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: tokens.text,
          minimumSize: const Size(44, 44),
          iconSize: 21,
          highlightColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: tokens.surface,
        selectedColor: tokens.brandFill,
        disabledColor: tokens.surface,
        side: BorderSide(color: tokens.hairline),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        labelStyle: textTheme.labelMedium?.copyWith(
          color: tokens.textSecondary,
        ),
        secondaryLabelStyle: textTheme.labelMedium?.copyWith(
          color: tokens.onBrand,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        showCheckmark: false,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: tokens.raised,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        titleTextStyle: textTheme.headlineSmall,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: tokens.textSecondary,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: tokens.raised,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: tokens.raised,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.xl),
          ),
        ),
        showDragHandle: true,
        dragHandleColor: tokens.hairline,
        dragHandleSize: const Size(40, 4),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: tokens.raised,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: tokens.text),
        actionTextColor: tokens.brand,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        insetPadding: const EdgeInsets.all(AppSpace.md),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: tokens.brand,
        inactiveTrackColor: tokens.hairline,
        thumbColor: tokens.brand,
        overlayColor: tokens.brandSoft,
        trackHeight: 3,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: tokens.brand,
        linearTrackColor: tokens.hairline,
        circularTrackColor: tokens.hairline,
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return tokens.brandFill;
          }
          return Colors.transparent;
        }),
        checkColor: WidgetStatePropertyAll(tokens.onBrand),
        side: BorderSide(color: tokens.hairline, width: 1.4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return tokens.onBrand;
          return tokens.textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return tokens.brandFill;
          return tokens.hairline;
        }),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: tokens.raised,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: tokens.hairline),
        ),
        textStyle: textTheme.bodySmall?.copyWith(color: tokens.text),
        waitDuration: const Duration(milliseconds: 450),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: tokens.raised,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: tokens.surface,
        headerForegroundColor: tokens.text,
        dayForegroundColor: WidgetStatePropertyAll(tokens.text),
        todayForegroundColor: WidgetStatePropertyAll(tokens.brand),
        todayBorder: BorderSide(color: tokens.brand),
        yearForegroundColor: WidgetStatePropertyAll(tokens.textSecondary),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: tokens.raised,
        dialBackgroundColor: tokens.surface,
        dialHandColor: tokens.brand,
        hourMinuteColor: tokens.surface,
        hourMinuteTextColor: tokens.text,
        entryModeIconColor: tokens.textSecondary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: tokens.textSecondary,
        textColor: tokens.text,
        titleTextStyle: textTheme.bodyLarge,
        subtitleTextStyle: textTheme.bodySmall?.copyWith(
          color: tokens.textSecondary,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpace.md,
          vertical: 2,
        ),
      ),
    );
  }
}

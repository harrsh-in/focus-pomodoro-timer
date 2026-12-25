import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_typography.dart';

abstract final class AppTheme {
  static const screenPadding = 16.0;
  static const cardPadding = 16.0;
  static const minTouchTarget = 48.0;
  static const minRowHeight = 52.0;
  static const rowGap = 16.0;
  static const rowIconSize = 22.0;
  static const hairlineWidth = 0.5;

  // The only corner of the app. Flutter makes it smaller on a shape that is too small for it.
  static const _corner = Radius.circular(16);
  static const corners = BorderRadius.all(_corner);
  static const topCorners = BorderRadius.vertical(top: _corner);

  static final dark = _build(AppColors.dark, Brightness.dark);
  static final light = _build(AppColors.light, Brightness.light);

  // Transparent status bar and a navigation bar matching the bottom bar, with icons readable on the active theme.
  static SystemUiOverlayStyle overlayStyle(
    AppColors colors,
    Brightness brightness,
  ) {
    final icons = brightness == Brightness.dark
        ? Brightness.light
        : Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: icons,
      statusBarBrightness: brightness,
      systemNavigationBarColor: colors.bgSurface,
      systemNavigationBarIconBrightness: icons,
    );
  }

  static ThemeData _build(AppColors colors, Brightness brightness) {
    final type = AppTypography(colors);
    final tabStyle = type.bodyPrimary.copyWith(
      fontWeight: FontWeight.w500,
      letterSpacing: 0.1,
    );
    // A hairline outline, so a dialog stays visible on a surface of the same colour.
    final dialogShape = RoundedRectangleBorder(
      borderRadius: corners,
      side: BorderSide(color: colors.borderSubtle),
    );

    return ThemeData(
      brightness: brightness,
      // Not fromSeed: it would add its own tints.
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: colors.accent,
        onPrimary: colors.onAccent,
        secondary: colors.accent,
        onSecondary: colors.onAccent,
        error: colors.statusDanger,
        onError: colors.bgSurface,
        surface: colors.bgCanvas,
        onSurface: colors.textPrimary,
        onSurfaceVariant: colors.textPrimary,
        surfaceContainerLow: colors.bgSurface,
        surfaceContainer: colors.bgSurface,
        surfaceContainerHigh: colors.bgSurface,
        outline: colors.borderInteractive,
        outlineVariant: colors.borderSubtle,
        surfaceTint: Colors.transparent,
      ),
      extensions: [colors],
      textTheme: TextTheme(
        displayLarge: type.displayTimer,
        titleLarge: type.headingScreen,
        titleSmall: type.headingSection,
        bodyLarge: type.bodyPrimary,
        bodyMedium: type.bodySecondary,
        labelLarge: type.labelPill,
        labelSmall: type.captionMono,
      ),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      // No tap ripple anywhere in the app (user choice).
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      navigationBarTheme: NavigationBarThemeData(
        height: 60,
        elevation: 0,
        backgroundColor: colors.bgSurface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: colors.textPrimary,
        unselectedLabelColor: colors.textSecondary,
        labelStyle: tabStyle,
        unselectedLabelStyle: tabStyle,
        indicatorColor: colors.accent,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: colors.borderSubtle,
        dividerHeight: hairlineWidth,
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      dividerTheme: DividerThemeData(
        color: colors.borderSubtle,
        thickness: hairlineWidth,
        space: hairlineWidth,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(44),
          shape: const RoundedRectangleBorder(borderRadius: corners),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: colors.textPrimary,
          disabledForegroundColor: colors.textMuted,
          overlayColor: Colors.transparent,
        ),
      ),
      switchTheme: const SwitchThemeData(
        overlayColor: WidgetStatePropertyAll(Colors.transparent),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.bgSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalElevation: 0,
        showDragHandle: true,
        dragHandleColor: colors.borderInteractive,
        shape: const RoundedRectangleBorder(borderRadius: topCorners),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.bgSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: dialogShape,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colors.bgSurface,
        contentTextStyle: type.bodyPrimary,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: dialogShape,
      ),
      textSelectionTheme: TextSelectionThemeData(
        selectionColor: colors.accent.withValues(alpha: 0.3),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.bgCanvas,
        hintStyle: type.bodySecondary,
        enabledBorder: OutlineInputBorder(
          borderRadius: corners,
          borderSide: BorderSide(color: colors.borderInteractive),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: corners,
          borderSide: BorderSide(color: colors.accent),
        ),
      ),
    );
  }
}

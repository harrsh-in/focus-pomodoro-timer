import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_typography.dart';

abstract final class AppTheme {
  static const screenPadding = 20.0;
  static const cardPadding = 16.0;
  static const cardRadius = 12.0;
  static const minTouchTarget = 48.0;
  static const minRowHeight = 56.0;

  static final dark = _build(AppColors.dark, Brightness.dark);
  static final light = _build(AppColors.light, Brightness.light);

  // Transparent status bar and a navigation bar matching the canvas, with icons readable on the active theme.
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
      systemNavigationBarColor: colors.bgCanvas,
      systemNavigationBarIconBrightness: icons,
    );
  }

  static ThemeData _build(AppColors colors, Brightness brightness) {
    final type = AppTypography(colors);
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: colors.accentFocus,
      onPrimary: colors.accentFocusOnFill,
      secondary: colors.accentBreak,
      onSecondary: colors.accentBreakOnFill,
      error: colors.statusDanger,
      onError: colors.bgCanvas,
      surface: colors.bgCanvas,
      onSurface: colors.textPrimary,
      onSurfaceVariant: colors.textSecondary,
      surfaceContainerLow: colors.bgSurface,
      surfaceContainer: colors.bgSurface,
      surfaceContainerHigh: colors.bgSurfaceElevated,
      surfaceContainerHighest: colors.bgSurfaceElevated,
      outline: colors.borderInteractive,
      outlineVariant: colors.borderSubtle,
      surfaceTint: Colors.transparent,
    );

    final cardShape = RoundedRectangleBorder(
      borderRadius: const BorderRadius.all(Radius.circular(cardRadius)),
      side: BorderSide(color: colors.borderSubtle),
    );
    const inputRadius = BorderRadius.all(Radius.circular(cardRadius));
    Color selectedOr(Set<WidgetState> states, Color selected, Color other) =>
        states.contains(WidgetState.selected) ? selected : other;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      extensions: [colors],
      scaffoldBackgroundColor: colors.bgCanvas,
      canvasColor: colors.bgCanvas,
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
      splashFactory: InkRipple.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: colors.bgCanvas,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: type.headingScreen,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        elevation: 0,
        backgroundColor: colors.bgCanvas,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => type.labelPill.copyWith(
            color: selectedOr(states, colors.textPrimary, colors.textSecondary),
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: selectedOr(states, colors.textPrimary, colors.textSecondary),
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: colors.bgSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: cardShape,
      ),
      dividerTheme: DividerThemeData(
        color: colors.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.bgSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalElevation: 0,
        showDragHandle: true,
        dragHandleColor: colors.borderInteractive,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.bgSurfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: cardShape,
        titleTextStyle: type.headingScreen,
        contentTextStyle: type.bodySecondary,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colors.bgSurfaceElevated,
        contentTextStyle: type.bodyPrimary,
        actionTextColor: colors.accentBreak,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => selectedOr(
            states,
            colors.accentFocusOnFill,
            colors.textSecondary,
          ),
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) =>
              selectedOr(states, colors.accentFocus, colors.bgSurfaceElevated),
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) =>
              selectedOr(states, colors.accentFocus, colors.borderInteractive),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: colors.accentFocus,
        selectionColor: colors.accentBreak.withValues(alpha: 0.3),
        selectionHandleColor: colors.accentFocus,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.bgCanvas,
        hintStyle: type.bodySecondary,
        enabledBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: colors.borderInteractive),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: colors.accentFocus),
        ),
      ),
    );
  }
}

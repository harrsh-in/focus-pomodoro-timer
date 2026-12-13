import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_typography.dart';

abstract final class AppTheme {
  static const screenPadding = 20.0;
  static const cardPadding = 16.0;
  static const cardRadius = 12.0;
  static const minTouchTarget = 48.0;

  static final dark = _build(AppColors.dark, Brightness.dark);
  static final light = _build(AppColors.light, Brightness.light);

  /// Transparent status bar and a navigation bar matching the canvas, with
  /// icons readable on the active theme.
  static SystemUiOverlayStyle overlayStyle(AppColors c, Brightness b) {
    final icons = b == Brightness.dark ? Brightness.light : Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: icons,
      statusBarBrightness: b,
      systemNavigationBarColor: c.bgCanvas,
      systemNavigationBarIconBrightness: icons,
    );
  }

  static ThemeData _build(AppColors c, Brightness brightness) {
    final t = AppTypography(c);
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: c.accentFocus,
      onPrimary: c.accentFocusOnFill,
      secondary: c.accentBreak,
      onSecondary: c.accentBreakOnFill,
      error: c.statusDanger,
      onError: c.bgCanvas,
      surface: c.bgCanvas,
      onSurface: c.textPrimary,
      onSurfaceVariant: c.textSecondary,
      surfaceContainerLow: c.bgSurface,
      surfaceContainer: c.bgSurface,
      surfaceContainerHigh: c.bgSurfaceElevated,
      surfaceContainerHighest: c.bgSurfaceElevated,
      outline: c.borderInteractive,
      outlineVariant: c.borderSubtle,
      surfaceTint: Colors.transparent,
    );

    final cardShape = RoundedRectangleBorder(
      borderRadius: const BorderRadius.all(Radius.circular(cardRadius)),
      side: BorderSide(color: c.borderSubtle),
    );
    final inputRadius = const BorderRadius.all(Radius.circular(cardRadius));
    Color selectedOr(Set<WidgetState> states, Color selected, Color other) =>
        states.contains(WidgetState.selected) ? selected : other;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      extensions: [c],
      scaffoldBackgroundColor: c.bgCanvas,
      canvasColor: c.bgCanvas,
      textTheme: TextTheme(
        displayLarge: t.displayTimer,
        titleLarge: t.headingScreen,
        titleSmall: t.headingSection,
        bodyLarge: t.bodyPrimary,
        bodyMedium: t.bodySecondary,
        labelLarge: t.labelPill,
        labelSmall: t.captionMono,
      ),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      splashFactory: InkRipple.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: c.bgCanvas,
        foregroundColor: c.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: t.headingScreen,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        elevation: 0,
        backgroundColor: c.bgCanvas,
        surfaceTintColor: Colors.transparent,
        indicatorColor: c.bgSurfaceElevated,
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => t.labelPill.copyWith(
            color: selectedOr(states, c.textPrimary, c.textSecondary),
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: selectedOr(states, c.textPrimary, c.textSecondary),
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: c.bgSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: cardShape,
      ),
      dividerTheme: DividerThemeData(
        color: c.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.bgSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalElevation: 0,
        showDragHandle: true,
        dragHandleColor: c.borderInteractive,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.bgSurfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: cardShape,
        titleTextStyle: t.headingScreen,
        contentTextStyle: t.bodySecondary,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.bgSurfaceElevated,
        contentTextStyle: t.bodyPrimary,
        actionTextColor: c.accentBreak,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => selectedOr(states, c.accentFocusOnFill, c.textSecondary),
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => selectedOr(states, c.accentFocus, c.bgSurfaceElevated),
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => selectedOr(states, c.accentFocus, c.borderInteractive),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: c.accentFocus,
        selectionColor: c.accentBreak.withValues(alpha: 0.3),
        selectionHandleColor: c.accentFocus,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.bgCanvas,
        hintStyle: t.bodySecondary,
        enabledBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: c.borderInteractive),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: c.accentFocus),
        ),
      ),
    );
  }
}

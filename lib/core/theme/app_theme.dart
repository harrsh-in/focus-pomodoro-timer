import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_typography.dart';

abstract final class AppTheme {
  static const screenPadding = 20.0;
  static const cardPadding = 16.0;
  static const cardRadius = 12.0;
  static const minTouchTarget = 48.0;

  static final dark = _buildDark();

  static ThemeData _buildDark() {
    const colorScheme = ColorScheme.dark(
      primary: AppColors.accentFocus,
      onPrimary: AppColors.accentFocusOnFill,
      secondary: AppColors.accentBreak,
      onSecondary: AppColors.accentBreakOnFill,
      error: AppColors.statusDanger,
      onError: AppColors.bgCanvas,
      surface: AppColors.bgCanvas,
      onSurface: AppColors.textPrimary,
      onSurfaceVariant: AppColors.textSecondary,
      surfaceContainerLow: AppColors.bgSurface,
      surfaceContainer: AppColors.bgSurface,
      surfaceContainerHigh: AppColors.bgSurfaceElevated,
      surfaceContainerHighest: AppColors.bgSurfaceElevated,
      outline: AppColors.borderInteractive,
      outlineVariant: AppColors.borderSubtle,
      surfaceTint: Colors.transparent,
    );

    const textTheme = TextTheme(
      displayLarge: AppTypography.displayTimer,
      titleLarge: AppTypography.headingScreen,
      titleSmall: AppTypography.headingSection,
      bodyLarge: AppTypography.bodyPrimary,
      bodyMedium: AppTypography.bodySecondary,
      labelLarge: AppTypography.labelPill,
      labelSmall: AppTypography.captionMono,
    );

    const cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(cardRadius)),
      side: BorderSide(color: AppColors.borderSubtle),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.bgCanvas,
      canvasColor: AppColors.bgCanvas,
      textTheme: textTheme,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      splashFactory: InkRipple.splashFactory,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.bgCanvas,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppTypography.headingScreen,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        elevation: 0,
        backgroundColor: AppColors.bgCanvas,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.bgSurfaceElevated,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => AppTypography.labelPill.copyWith(
            color: states.contains(WidgetState.selected)
                ? AppColors.textPrimary
                : AppColors.textSecondary,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? AppColors.textPrimary
                : AppColors.textSecondary,
          ),
        ),
      ),
      cardTheme: const CardThemeData(
        color: AppColors.bgSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: cardShape,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.bgSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalElevation: 0,
        showDragHandle: true,
        dragHandleColor: AppColors.borderInteractive,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: AppColors.bgSurfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: cardShape,
        titleTextStyle: AppTypography.headingScreen,
        contentTextStyle: AppTypography.bodySecondary,
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.bgSurfaceElevated,
        contentTextStyle: AppTypography.bodyPrimary,
        actionTextColor: AppColors.accentBreak,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.accentFocusOnFill
              : AppColors.textSecondary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.accentFocus
              : AppColors.bgSurfaceElevated,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.accentFocus
              : AppColors.borderInteractive,
        ),
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppColors.accentFocus,
        selectionColor: AppColors.borderInteractive,
        selectionHandleColor: AppColors.accentFocus,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: AppColors.bgCanvas,
        hintStyle: AppTypography.bodySecondary,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(cardRadius)),
          borderSide: BorderSide(color: AppColors.borderInteractive),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(cardRadius)),
          borderSide: BorderSide(color: AppColors.accentFocus),
        ),
      ),
    );
  }
}

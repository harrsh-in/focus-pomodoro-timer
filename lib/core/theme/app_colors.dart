import 'package:material_ui/material_ui.dart';

/// Color tokens from docs/ui-design.md §3, one palette per brightness.
/// Contrast ratios are verified in test/core/theme/app_colors_test.dart.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bgCanvas,
    required this.bgSurface,
    required this.bgSurfaceElevated,
    required this.borderSubtle,
    required this.borderInteractive,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accentFocus,
    required this.accentFocusOnFill,
    required this.accentBreak,
    required this.accentBreakOnFill,
    required this.statusDanger,
  });

  static const dark = AppColors(
    bgCanvas: Color(0xFF09090B),
    bgSurface: Color(0xFF141417),
    bgSurfaceElevated: Color(0xFF1E1E24),
    borderSubtle: Color(0xFF27272A),
    borderInteractive: Color(0xFF63636B),
    textPrimary: Color(0xFFFAFAFA),
    textSecondary: Color(0xFFA1A1AA),
    textMuted: Color(0xFF71717A),
    accentFocus: Color(0xFFF4F4F5),
    accentFocusOnFill: Color(0xFF09090B),
    accentBreak: Color(0xFF38BDF8),
    accentBreakOnFill: Color(0xFF09090B),
    statusDanger: Color(0xFFF87171),
  );

  static const light = AppColors(
    bgCanvas: Color(0xFFFFFFFF),
    bgSurface: Color(0xFFF4F4F5),
    bgSurfaceElevated: Color(0xFFFFFFFF),
    borderSubtle: Color(0xFFE4E4E7),
    borderInteractive: Color(0xFF85858E),
    textPrimary: Color(0xFF18181B),
    textSecondary: Color(0xFF52525B),
    textMuted: Color(0xFF71717A),
    accentFocus: Color(0xFF18181B),
    accentFocusOnFill: Color(0xFFFAFAFA),
    accentBreak: Color(0xFF0369A1),
    accentBreakOnFill: Color(0xFFFFFFFF),
    statusDanger: Color(0xFFB91C1C),
  );

  /// The neutral preset tag color. It is near-white, so it is drawn with
  /// [accentFocus] to stay visible in both themes.
  static const neutralTagHex = 0xFFF4F4F5;

  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>()!;

  final Color bgCanvas;
  final Color bgSurface;
  final Color bgSurfaceElevated;
  final Color borderSubtle;
  final Color borderInteractive;
  final Color textPrimary;
  final Color textSecondary;

  /// Large text (>= 24px) and disabled states only; fails AA for body text.
  final Color textMuted;
  final Color accentFocus;
  final Color accentFocusOnFill;
  final Color accentBreak;
  final Color accentBreakOnFill;
  final Color statusDanger;

  /// Display color for a stored tag color.
  Color tag(int colorHex) =>
      colorHex == neutralTagHex ? accentFocus : Color(colorHex);

  @override
  AppColors copyWith({
    Color? bgCanvas,
    Color? bgSurface,
    Color? bgSurfaceElevated,
    Color? borderSubtle,
    Color? borderInteractive,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accentFocus,
    Color? accentFocusOnFill,
    Color? accentBreak,
    Color? accentBreakOnFill,
    Color? statusDanger,
  }) {
    return AppColors(
      bgCanvas: bgCanvas ?? this.bgCanvas,
      bgSurface: bgSurface ?? this.bgSurface,
      bgSurfaceElevated: bgSurfaceElevated ?? this.bgSurfaceElevated,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      borderInteractive: borderInteractive ?? this.borderInteractive,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accentFocus: accentFocus ?? this.accentFocus,
      accentFocusOnFill: accentFocusOnFill ?? this.accentFocusOnFill,
      accentBreak: accentBreak ?? this.accentBreak,
      accentBreakOnFill: accentBreakOnFill ?? this.accentBreakOnFill,
      statusDanger: statusDanger ?? this.statusDanger,
    );
  }

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      bgCanvas: mix(bgCanvas, other.bgCanvas),
      bgSurface: mix(bgSurface, other.bgSurface),
      bgSurfaceElevated: mix(bgSurfaceElevated, other.bgSurfaceElevated),
      borderSubtle: mix(borderSubtle, other.borderSubtle),
      borderInteractive: mix(borderInteractive, other.borderInteractive),
      textPrimary: mix(textPrimary, other.textPrimary),
      textSecondary: mix(textSecondary, other.textSecondary),
      textMuted: mix(textMuted, other.textMuted),
      accentFocus: mix(accentFocus, other.accentFocus),
      accentFocusOnFill: mix(accentFocusOnFill, other.accentFocusOnFill),
      accentBreak: mix(accentBreak, other.accentBreak),
      accentBreakOnFill: mix(accentBreakOnFill, other.accentBreakOnFill),
      statusDanger: mix(statusDanger, other.statusDanger),
    );
  }
}

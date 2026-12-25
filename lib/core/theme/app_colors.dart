import 'package:material_ui/material_ui.dart';

import 'tag_palette.dart';

// Color tokens from docs/ui-design.md §3, one palette per brightness, the same as in the owner's Nudge app: one blue accent on plain grey surfaces. Contrast ratios are verified in test/core/theme/app_colors_test.dart.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors._({
    required this.bgCanvas,
    required this.bgSurface,
    required this.borderSubtle,
    required this.borderInteractive,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accentSoft,
    required this.accentStrong,
    required this.accentBreak,
    required this.accentBreakSoft,
    required this.statusDanger,
  });

  static const dark = AppColors._(
    bgCanvas: Color(0xFF18191C),
    bgSurface: Color(0xFF242529),
    borderSubtle: Color(0xFF37393F),
    borderInteractive: Color(0xFF858993),
    textPrimary: Color(0xFFF5F6F8),
    textSecondary: Color(0xFFC2C5CC),
    textMuted: Color(0xFFABAEB7),
    accentSoft: Color(0xFF122B52),
    accentStrong: Color(0xFFB9D4FF),
    accentBreak: Color(0xFF2CC768),
    accentBreakSoft: Color(0xFF0F5230),
    statusDanger: Color(0xFFFF8F8A),
  );

  static const light = AppColors._(
    bgCanvas: Color(0xFFF3F4F6),
    bgSurface: Color(0xFFFFFFFF),
    borderSubtle: Color(0xFFE4E6EA),
    borderInteractive: Color(0xFF82868F),
    textPrimary: Color(0xFF17181C),
    textSecondary: Color(0xFF52555D),
    textMuted: Color(0xFF5E626B),
    accentSoft: Color(0xFFDBE8FF),
    accentStrong: Color(0xFF0B2F73),
    accentBreak: Color(0xFF149A44),
    accentBreakSoft: Color(0xFFCDF4D8),
    statusDanger: Color(0xFFC8141E),
  );

  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>() ?? dark;

  // The screen.
  final Color bgCanvas;

  // What lies on the screen: bottom bar, cards, bands, sheets, dialogs.
  final Color bgSurface;

  // Hairlines and quiet fills, such as the round buttons and the tag pill.
  final Color borderSubtle;

  // Outlines of what can be tapped, at 3:1.
  final Color borderInteractive;
  final Color textPrimary;
  final Color textSecondary;

  // For what cannot be tapped now. Still 4.5:1 on every surface.
  final Color textMuted;

  // The accent, the same in both themes: what is selected, the focus ring and what to tap next. Only for fills, bars and outlines, never for text or thin icons, as no single shade is easy to read in both themes.
  Color get accent => const Color(0xFF1F6FEB);
  Color get onAccent => const Color(0xFFFFFFFF);

  // The track under the accent.
  final Color accentSoft;

  // A step past the accent, for days that met the goal in the heatmap.
  final Color accentStrong;

  // The break ring (user choice: green) and the track under it. For shapes and large text only.
  final Color accentBreak;
  final Color accentBreakSoft;
  final Color statusDanger;

  // Display color for a stored tag color.
  Color tag(int colorHex) =>
      colorHex == TagPalette.neutral ? textPrimary : Color(colorHex);

  // Flutter asks for it, but the app never changes a single color.
  @override
  AppColors copyWith() => this;

  // Blends every color while the theme switches between light and dark.
  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color mix(Color from, Color to) => Color.lerp(from, to, t) ?? to;
    return AppColors._(
      bgCanvas: mix(bgCanvas, other.bgCanvas),
      bgSurface: mix(bgSurface, other.bgSurface),
      borderSubtle: mix(borderSubtle, other.borderSubtle),
      borderInteractive: mix(borderInteractive, other.borderInteractive),
      textPrimary: mix(textPrimary, other.textPrimary),
      textSecondary: mix(textSecondary, other.textSecondary),
      textMuted: mix(textMuted, other.textMuted),
      accentSoft: mix(accentSoft, other.accentSoft),
      accentStrong: mix(accentStrong, other.accentStrong),
      accentBreak: mix(accentBreak, other.accentBreak),
      accentBreakSoft: mix(accentBreakSoft, other.accentBreakSoft),
      statusDanger: mix(statusDanger, other.statusDanger),
    );
  }
}

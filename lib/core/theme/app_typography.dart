import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

// Type scale from docs/ui-design.md §4, in the default weight of the system font, colored from the active palette. Line heights are expressed as `height` multipliers of the font size.
class AppTypography {
  const AppTypography(this._colors);

  factory AppTypography.of(BuildContext context) =>
      AppTypography(AppColors.of(context));

  static const tabularFigures = [FontFeature.tabularFigures()];

  // Named in each style, or Material's own weight for buttons and labels comes through.
  static const _weight = FontWeight.w400;

  final AppColors _colors;

  static const _displayTimer = TextStyle(
    fontSize: 64,
    height: 72 / 64,
    fontWeight: _weight,
    letterSpacing: -1.5,
    fontFeatures: tabularFigures,
  );

  static const _headingScreen = TextStyle(
    fontSize: 22,
    height: 28 / 22,
    fontWeight: _weight,
  );

  static const _headingSection = TextStyle(
    fontSize: 14,
    height: 20 / 14,
    fontWeight: _weight,
    letterSpacing: 0.8,
  );

  static const _bodyPrimary = TextStyle(
    fontSize: 15,
    height: 22 / 15,
    fontWeight: _weight,
  );

  static const _bodySecondary = TextStyle(
    fontSize: 13,
    height: 18 / 13,
    fontWeight: _weight,
  );

  static const _labelPill = TextStyle(
    fontSize: 13,
    height: 18 / 13,
    fontWeight: _weight,
    letterSpacing: 0.2,
  );

  static const _labelTab = TextStyle(fontSize: 11, fontWeight: _weight);

  static const _captionMono = TextStyle(
    fontSize: 12,
    height: 16 / 12,
    fontWeight: _weight,
    fontFeatures: tabularFigures,
  );

  TextStyle get displayTimer =>
      _displayTimer.copyWith(color: _colors.textPrimary);

  TextStyle get headingScreen =>
      _headingScreen.copyWith(color: _colors.textPrimary);

  // Callers pass uppercase strings; TextStyle cannot transform case.
  TextStyle get headingSection =>
      _headingSection.copyWith(color: _colors.textSecondary);

  TextStyle get bodyPrimary =>
      _bodyPrimary.copyWith(color: _colors.textPrimary);

  TextStyle get bodySecondary =>
      _bodySecondary.copyWith(color: _colors.textSecondary);

  TextStyle get labelPill => _labelPill.copyWith(color: _colors.textPrimary);

  // The bottom bar, which fades its colour itself.
  TextStyle get labelTab => _labelTab;

  TextStyle get captionMono =>
      _captionMono.copyWith(color: _colors.textSecondary);
}

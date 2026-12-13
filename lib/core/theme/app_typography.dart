import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Type scale from docs/ui-design.md §4. Line heights are expressed as
/// `height` multipliers of the font size.
abstract final class AppTypography {
  static const tabularFigures = [FontFeature.tabularFigures()];

  static const displayTimer = TextStyle(
    fontSize: 64,
    height: 72 / 64,
    fontWeight: FontWeight.w600,
    letterSpacing: -1.5,
    fontFeatures: tabularFigures,
    color: AppColors.textPrimary,
  );

  static const headingScreen = TextStyle(
    fontSize: 22,
    height: 28 / 22,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.3,
    color: AppColors.textPrimary,
  );

  /// Callers pass uppercase strings; TextStyle cannot transform case.
  static const headingSection = TextStyle(
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.8,
    color: AppColors.textSecondary,
  );

  static const bodyPrimary = TextStyle(
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
  );

  static const bodySecondary = TextStyle(
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
  );

  static const labelPill = TextStyle(
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.2,
    color: AppColors.textPrimary,
  );

  static const captionMono = TextStyle(
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w500,
    fontFeatures: tabularFigures,
    color: AppColors.textSecondary,
  );
}

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';

// Fill for a heat level, in shades of the accent. Level 0 has no fill, only an outline.
Color heatFill(AppColors colors, int level) => switch (level) {
  1 => colors.accentSoft,
  2 => colors.accent,
  3 => colors.accentStrong,
  _ => Colors.transparent,
};

// Outline for a heat level. The fill of level 1 is close to the surface, so it needs one too.
Color? heatOutline(AppColors colors, int level) => switch (level) {
  0 => colors.borderSubtle,
  1 => colors.accent,
  _ => null,
};

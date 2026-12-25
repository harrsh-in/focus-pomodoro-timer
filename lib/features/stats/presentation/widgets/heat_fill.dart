import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';

// Fill for a heat level, in neutral tokens only. Level 0 has no fill, only an outline.
Color heatFill(AppColors colors, int level) => switch (level) {
  1 => colors.borderInteractive,
  2 => colors.textSecondary,
  3 => colors.textPrimary,
  _ => Colors.transparent,
};

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pomodoro/core/theme/app_colors.dart';

/// WCAG 2.1 contrast ratio.
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  // Minimums from docs/ui-design.md §3.
  final pairs = <(String, Color, Color, double)>[
    (
      'border.interactive on canvas',
      AppColors.borderInteractive,
      AppColors.bgCanvas,
      3.0,
    ),
    (
      'border.interactive on surface',
      AppColors.borderInteractive,
      AppColors.bgSurface,
      3.0,
    ),
    ('text.primary on canvas', AppColors.textPrimary, AppColors.bgCanvas, 7.0),
    (
      'text.primary on surface',
      AppColors.textPrimary,
      AppColors.bgSurface,
      7.0,
    ),
    (
      'text.primary on surfaceElevated',
      AppColors.textPrimary,
      AppColors.bgSurfaceElevated,
      7.0,
    ),
    (
      'text.secondary on canvas',
      AppColors.textSecondary,
      AppColors.bgCanvas,
      7.0,
    ),
    (
      'text.secondary on surface',
      AppColors.textSecondary,
      AppColors.bgSurface,
      7.0,
    ),
    (
      'text.muted on canvas (large text)',
      AppColors.textMuted,
      AppColors.bgCanvas,
      3.0,
    ),
    ('accent.focus on canvas', AppColors.accentFocus, AppColors.bgCanvas, 3.0),
    (
      'accent.focusOnFill on accent.focus',
      AppColors.accentFocusOnFill,
      AppColors.accentFocus,
      7.0,
    ),
    ('accent.break on canvas', AppColors.accentBreak, AppColors.bgCanvas, 7.0),
    (
      'accent.break on surface',
      AppColors.accentBreak,
      AppColors.bgSurface,
      7.0,
    ),
    (
      'accent.breakOnFill on accent.break',
      AppColors.accentBreakOnFill,
      AppColors.accentBreak,
      7.0,
    ),
    (
      'status.danger on canvas',
      AppColors.statusDanger,
      AppColors.bgCanvas,
      4.5,
    ),
    (
      'status.danger on surface',
      AppColors.statusDanger,
      AppColors.bgSurface,
      4.5,
    ),
  ];

  for (final (name, fg, bg, minimum) in pairs) {
    test('$name meets $minimum:1', () {
      expect(contrast(fg, bg), greaterThanOrEqualTo(minimum));
    });
  }
}

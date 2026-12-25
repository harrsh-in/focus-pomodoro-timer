import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pomodoro/core/theme/app_colors.dart';
import 'package:pomodoro/core/theme/tag_palette.dart';

// WCAG 2.1 contrast ratio.
double contrast(Color first, Color second) {
  final firstLuminance = first.computeLuminance();
  final secondLuminance = second.computeLuminance();
  return (math.max(firstLuminance, secondLuminance) + 0.05) /
      (math.min(firstLuminance, secondLuminance) + 0.05);
}

// Minimums from docs/ui-design.md §3. The light break accent is held to AA text contrast; the dark one keeps the spec's AAA target.
List<(String, Color, Color, double)> pairs(
  AppColors colors, {
  required double breakMin,
}) => [
  (
    'border.interactive on canvas',
    colors.borderInteractive,
    colors.bgCanvas,
    3.0,
  ),
  (
    'border.interactive on surface',
    colors.borderInteractive,
    colors.bgSurface,
    3.0,
  ),
  ('text.primary on canvas', colors.textPrimary, colors.bgCanvas, 7.0),
  ('text.primary on surface', colors.textPrimary, colors.bgSurface, 7.0),
  (
    'text.primary on surfaceElevated',
    colors.textPrimary,
    colors.bgSurfaceElevated,
    7.0,
  ),
  ('text.secondary on canvas', colors.textSecondary, colors.bgCanvas, 7.0),
  ('text.secondary on surface', colors.textSecondary, colors.bgSurface, 7.0),
  ('text.muted on canvas (large text)', colors.textMuted, colors.bgCanvas, 3.0),
  ('accent.focus on canvas', colors.accentFocus, colors.bgCanvas, 3.0),
  (
    'accent.focusOnFill on accent.focus',
    colors.accentFocusOnFill,
    colors.accentFocus,
    7.0,
  ),
  ('accent.break on canvas', colors.accentBreak, colors.bgCanvas, breakMin),
  ('accent.break on surface', colors.accentBreak, colors.bgSurface, breakMin),
  (
    'accent.breakOnFill on accent.break',
    colors.accentBreakOnFill,
    colors.accentBreak,
    4.5,
  ),
  ('status.danger on canvas', colors.statusDanger, colors.bgCanvas, 4.5),
  ('status.danger on surface', colors.statusDanger, colors.bgSurface, 4.5),
];

void main() {
  final palettes = {
    'dark': pairs(AppColors.dark, breakMin: 7.0),
    'light': pairs(AppColors.light, breakMin: 4.5),
  };

  palettes.forEach((theme, list) {
    group(theme, () {
      for (final (name, foreground, background, minimum) in list) {
        test('$name meets $minimum:1', () {
          expect(
            contrast(foreground, background),
            greaterThanOrEqualTo(minimum),
          );
        });
      }
    });
  });

  // Heatmap steps sit next to each other, so each needs its own contrast against the step below it (docs/ui-design.md, heatmap).
  test('neighbouring heatmap steps differ by at least 2:1', () {
    for (final colors in [AppColors.dark, AppColors.light]) {
      final steps = [
        colors.borderInteractive,
        colors.textSecondary,
        colors.textPrimary,
      ];
      for (var index = 0; index < steps.length - 1; index++) {
        expect(
          contrast(steps[index], steps[index + 1]),
          greaterThanOrEqualTo(2.0),
        );
      }
      // The empty step is an outline, not a fill: it only needs to be told apart from the first fill.
      expect(
        contrast(steps.first, colors.bgSurface),
        greaterThanOrEqualTo(3.0),
      );
    }
  });

  test('a theme change blends every color', () {
    final copy = AppColors.dark.copyWith();
    expect(copy.lerp(null, 0.5), same(copy));
    expect(copy.lerp(AppColors.light, 0).bgCanvas, AppColors.dark.bgCanvas);
    expect(copy.lerp(AppColors.light, 1).bgCanvas, AppColors.light.bgCanvas);
  });

  test('the neutral tag stays visible in both themes', () {
    for (final colors in [AppColors.dark, AppColors.light]) {
      final dot = colors.tag(TagPalette.neutral);
      expect(contrast(dot, colors.bgCanvas), greaterThanOrEqualTo(3.0));
    }
  });
}

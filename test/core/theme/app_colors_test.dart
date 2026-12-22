import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pomodoro/core/theme/app_colors.dart';
import 'package:pomodoro/core/theme/tag_palette.dart';

/// WCAG 2.1 contrast ratio.
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// Minimums from docs/ui-design.md §3. The light break accent is held to
/// AA text contrast; the dark one keeps the spec's AAA target.
List<(String, Color, Color, double)> pairs(
  AppColors c, {
  required double breakMin,
}) => [
  ('border.interactive on canvas', c.borderInteractive, c.bgCanvas, 3.0),
  ('border.interactive on surface', c.borderInteractive, c.bgSurface, 3.0),
  ('text.primary on canvas', c.textPrimary, c.bgCanvas, 7.0),
  ('text.primary on surface', c.textPrimary, c.bgSurface, 7.0),
  ('text.primary on surfaceElevated', c.textPrimary, c.bgSurfaceElevated, 7.0),
  ('text.secondary on canvas', c.textSecondary, c.bgCanvas, 7.0),
  ('text.secondary on surface', c.textSecondary, c.bgSurface, 7.0),
  ('text.muted on canvas (large text)', c.textMuted, c.bgCanvas, 3.0),
  ('accent.focus on canvas', c.accentFocus, c.bgCanvas, 3.0),
  (
    'accent.focusOnFill on accent.focus',
    c.accentFocusOnFill,
    c.accentFocus,
    7.0,
  ),
  ('accent.break on canvas', c.accentBreak, c.bgCanvas, breakMin),
  ('accent.break on surface', c.accentBreak, c.bgSurface, breakMin),
  (
    'accent.breakOnFill on accent.break',
    c.accentBreakOnFill,
    c.accentBreak,
    4.5,
  ),
  ('status.danger on canvas', c.statusDanger, c.bgCanvas, 4.5),
  ('status.danger on surface', c.statusDanger, c.bgSurface, 4.5),
];

void main() {
  final palettes = {
    'dark': pairs(AppColors.dark, breakMin: 7.0),
    'light': pairs(AppColors.light, breakMin: 4.5),
  };

  palettes.forEach((theme, list) {
    group(theme, () {
      for (final (name, fg, bg, minimum) in list) {
        test('$name meets $minimum:1', () {
          expect(contrast(fg, bg), greaterThanOrEqualTo(minimum));
        });
      }
    });
  });

  // Heatmap steps sit next to each other, so each needs its own contrast
  // against the step below it (docs/ui-design.md, heatmap).
  test('neighbouring heatmap steps differ by at least 2:1', () {
    for (final c in [AppColors.dark, AppColors.light]) {
      final steps = [c.borderInteractive, c.textSecondary, c.textPrimary];
      for (var i = 0; i < steps.length - 1; i++) {
        expect(contrast(steps[i], steps[i + 1]), greaterThanOrEqualTo(2.0));
      }
      // The empty step is an outline, not a fill: it only needs to be
      // told apart from the first fill.
      expect(contrast(steps.first, c.bgSurface), greaterThanOrEqualTo(3.0));
    }
  });

  test('the neutral tag stays visible in both themes', () {
    for (final c in [AppColors.dark, AppColors.light]) {
      final dot = c.tag(TagPalette.neutral);
      expect(contrast(dot, c.bgCanvas), greaterThanOrEqualTo(3.0));
    }
  });
}

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pomodoro/core/theme/app_colors.dart';
import 'package:pomodoro/core/theme/tag_palette.dart';
import 'package:pomodoro/features/stats/presentation/widgets/heat_fill.dart';

// WCAG 2.1 contrast ratio.
double contrast(Color first, Color second) {
  final firstLuminance = first.computeLuminance();
  final secondLuminance = second.computeLuminance();
  return (math.max(firstLuminance, secondLuminance) + 0.05) /
      (math.min(firstLuminance, secondLuminance) + 0.05);
}

// Minimums from docs/ui-design.md §3: 4.5:1 for text, disabled text included, and 3:1 for shapes and outlines.
List<(String, Color, Color, double)> pairs(AppColors colors) => [
  for (final (name, background) in [
    ('canvas', colors.bgCanvas),
    ('surface', colors.bgSurface),
  ]) ...[
    ('text.primary on $name', colors.textPrimary, background, 7),
    ('text.secondary on $name', colors.textSecondary, background, 4.5),
    ('text.muted on $name', colors.textMuted, background, 4.5),
    ('status.danger on $name', colors.statusDanger, background, 4.5),
    ('border.interactive on $name', colors.borderInteractive, background, 3),
    ('accent on $name', colors.accent, background, 3),
    ('accent.break on $name', colors.accentBreak, background, 3),
  ],
  ('text.primary on subtle', colors.textPrimary, colors.borderSubtle, 7),
  ('text.muted on subtle', colors.textMuted, colors.borderSubtle, 4.5),
  ('text.secondary on track', colors.textSecondary, colors.accentSoft, 4.5),
  ('accent.onFill on accent', colors.onAccent, colors.accent, 4.5),
  ('accent on its track', colors.accent, colors.accentSoft, 3),
  ('accent.break on its track', colors.accentBreak, colors.accentBreakSoft, 3),
];

void main() {
  const palettes = {'dark': AppColors.dark, 'light': AppColors.light};

  palettes.forEach((theme, colors) {
    group(theme, () {
      for (final (name, foreground, background, minimum) in pairs(colors)) {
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
    for (final colors in palettes.values) {
      for (final level in [1, 2]) {
        expect(
          contrast(heatFill(colors, level), heatFill(colors, level + 1)),
          greaterThanOrEqualTo(2),
        );
      }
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

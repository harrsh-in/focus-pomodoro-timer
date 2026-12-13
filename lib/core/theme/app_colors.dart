import 'package:material_ui/material_ui.dart';

/// Color tokens from docs/ui-design.md §3. Contrast ratios are verified in
/// test/core/theme/app_colors_test.dart.
abstract final class AppColors {
  static const bgCanvas = Color(0xFF09090B);
  static const bgSurface = Color(0xFF141417);
  static const bgSurfaceElevated = Color(0xFF1E1E24);

  static const borderSubtle = Color(0xFF27272A);
  static const borderInteractive = Color(0xFF63636B);

  static const textPrimary = Color(0xFFFAFAFA);
  static const textSecondary = Color(0xFFA1A1AA);

  /// Large text (>= 24px) and disabled states only; fails AA for body text.
  static const textMuted = Color(0xFF71717A);

  static const accentFocus = Color(0xFFF4F4F5);
  static const accentFocusOnFill = Color(0xFF09090B);
  static const accentBreak = Color(0xFF38BDF8);
  static const accentBreakOnFill = Color(0xFF09090B);

  static const statusDanger = Color(0xFFF87171);
}

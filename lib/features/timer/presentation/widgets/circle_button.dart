import 'package:material_ui/material_ui.dart';

import '../../../../core/platform/haptics.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_theme.dart';

class CircleButton extends StatelessWidget {
  const CircleButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final enabled = onPressed != null;
    // The Semantics label already names the button for screen readers.
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: label,
        excludeSemantics: true,
        child: Material(
          color: colors.borderSubtle,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: withHaptic(onPressed),
            child: SizedBox.square(
              dimension: AppTheme.minTouchTarget,
              child: AnimatedSwitcher(
                duration: AppMotion.of(context, AppMotion.slide),
                switchInCurve: AppMotion.curve,
                child: Icon(
                  icon,
                  key: ValueKey((icon, enabled)),
                  color: enabled ? colors.textPrimary : colors.textMuted,
                  size: AppTheme.rowIconSize,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

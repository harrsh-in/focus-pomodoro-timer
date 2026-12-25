import 'package:material_ui/material_ui.dart';

import '../../../../core/platform/haptics.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/fade_on_change.dart';

// The one main action of the Timer screen: filled to start, a quiet outline to pause.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.isRunning,
    required this.onPressed,
  });

  final String label;
  final bool isRunning;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: withHaptic(onPressed),
          child: AnimatedContainer(
            duration: AppMotion.of(context, AppMotion.slide),
            curve: AppMotion.curve,
            width: 148,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isRunning ? colors.bgSurface : colors.accent,
              borderRadius: AppTheme.corners,
              border: Border.all(
                color: isRunning ? colors.borderInteractive : colors.accent,
              ),
            ),
            child: FadeOnChange(
              value: label,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.of(context).bodyPrimary.copyWith(
                  color: isRunning ? colors.textPrimary : colors.onAccent,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

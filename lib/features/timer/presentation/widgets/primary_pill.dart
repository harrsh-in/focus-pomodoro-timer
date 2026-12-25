import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

class PrimaryPill extends StatelessWidget {
  const PrimaryPill({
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
    final type = AppTypography.of(context);
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Material(
          color: isRunning ? colors.bgSurfaceElevated : colors.accentFocus,
          shape: StadiumBorder(
            side: isRunning
                ? BorderSide(color: colors.borderInteractive)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: SizedBox(
              width: 148,
              height: 56,
              child: Center(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.bodyPrimary.copyWith(
                    fontWeight: FontWeight.w600,
                    color: isRunning
                        ? colors.textPrimary
                        : colors.accentFocusOnFill,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../../../core/platform/haptics.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_theme.dart';

// One colour choice in the tag dialog.
class TagColorButton extends StatelessWidget {
  const TagColorButton({
    super.key,
    required this.colorHex,
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final int colorHex;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final fill = colors.tag(colorHex);
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      excludeSemantics: true,
      child: InkResponse(
        onTap: withHaptic(onTap),
        radius: 24,
        child: SizedBox.square(
          dimension: AppTheme.minTouchTarget,
          child: Center(
            child: AnimatedContainer(
              duration: AppMotion.of(context, AppMotion.fade),
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: fill,
                shape: BoxShape.circle,
                border: selected
                    ? Border.all(color: colors.textPrimary, width: 2)
                    : null,
              ),
              child: selected
                  ? Icon(
                      Icons.check,
                      size: 16,
                      // Swatches range from light to dark; pick a readable check.
                      color:
                          ThemeData.estimateBrightnessForColor(fill) ==
                              Brightness.dark
                          ? Colors.white
                          : Colors.black,
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

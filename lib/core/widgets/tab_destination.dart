import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';

// One tab of the bottom bar. Its icon and label fade in the same time as the screen above it: NavigationBar on its own switches both at once.
class TabDestination extends StatelessWidget {
  const TabDestination({
    super.key,
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final duration = AppMotion.of(context, AppMotion.slide);
    return TweenAnimationBuilder(
      tween: ColorTween(
        end: selected ? colors.textPrimary : colors.textSecondary,
      ),
      duration: duration,
      curve: AppMotion.curve,
      builder: (context, tint, _) => NavigationBarTheme(
        data: NavigationBarTheme.of(context).copyWith(
          labelTextStyle: WidgetStatePropertyAll(
            AppTypography.of(context).labelTab.copyWith(color: tint),
          ),
          iconTheme: WidgetStatePropertyAll(
            IconThemeData(size: AppTheme.rowIconSize, color: tint),
          ),
        ),
        child: NavigationDestination(
          icon: AnimatedSwitcher(
            duration: duration,
            switchInCurve: AppMotion.curve,
            child: Icon(
              selected ? selectedIcon : icon,
              key: ValueKey(selected),
            ),
          ),
          label: label,
        ),
      ),
    );
  }
}

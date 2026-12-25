import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';

// One block of the Overview: a full-width band on the surface colour with a gap above it. With a [title] it opens with the [icon] on the left and the title in a small tag in the middle.
class StatsPanel extends StatelessWidget {
  const StatsPanel({super.key, this.icon, this.title, required this.child});

  final IconData? icon;
  final String? title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: ColoredBox(
        color: colors.bgSurface,
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.cardPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              if (title case final title?)
                Row(
                  children: [
                    Icon(icon, size: AppTheme.rowIconSize),
                    Expanded(
                      child: Center(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.borderSubtle,
                            borderRadius: AppTheme.corners,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            // container: its own node, so it is not merged into the panel around it.
                            child: Semantics(
                              header: true,
                              container: true,
                              child: Text(
                                title,
                                style: AppTypography.of(context).bodyPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Balances the icon, so the tag stays in the middle.
                    const SizedBox(width: AppTheme.rowIconSize),
                  ],
                ),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

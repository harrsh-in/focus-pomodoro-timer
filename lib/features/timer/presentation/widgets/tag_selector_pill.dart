import 'package:material_ui/material_ui.dart';

import '../../../../core/domain/timer_models.dart';
import '../../../../core/platform/haptics.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/tag_dot.dart';

// Pill showing the active tag; opens the tag sheet. A null [onTap] shows it disabled, as while the timer runs.
class TagSelectorPill extends StatelessWidget {
  const TagSelectorPill({super.key, required this.tag, required this.onTap});

  final WorkTag? tag;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    final tag = this.tag;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: onTap == null
          ? 'Tag: ${tag?.name ?? 'None'}. Pause the timer to change'
          : 'Tag: ${tag?.name ?? 'None'}. Change tag',
      excludeSemantics: true,
      child: Material(
        color: colors.borderSubtle,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: withHaptic(onTap),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppTheme.minTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (tag != null) ...[
                    TagDot(color: colors.tag(tag.colorHex)),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      tag?.name ?? 'No tag',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.labelPill,
                    ),
                  ),
                  if (onTap != null) ...[
                    const SizedBox(width: 4),
                    Icon(
                      Icons.expand_more,
                      size: 18,
                      color: colors.textSecondary,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

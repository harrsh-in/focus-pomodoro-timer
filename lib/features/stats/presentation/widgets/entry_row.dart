import 'package:material_ui/material_ui.dart';

import '../../../../core/platform/haptics.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/tag_dot.dart';

// Layout of one recorded interval: tag dot, two lines of text, [trailing] and a delete button.
class EntryRow extends StatelessWidget {
  const EntryRow({
    super.key,
    required this.tagColorHex,
    required this.title,
    required this.times,
    required this.trailing,
    required this.onDelete,
  });

  // Null shows no dot.
  final int? tagColorHex;
  final String title;
  final String times;
  final Widget trailing;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppTheme.minRowHeight),
      child: Row(
        children: [
          SizedBox(
            width: 16,
            child: switch (tagColorHex) {
              final colorHex? => Align(
                alignment: Alignment.centerLeft,
                child: TagDot(color: colors.tag(colorHex)),
              ),
              null => null,
            },
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: type.bodyPrimary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  times,
                  style: type.bodySecondary.copyWith(
                    fontFeatures: AppTypography.tabularFigures,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing,
          SizedBox.square(
            dimension: AppTheme.minTouchTarget,
            child: IconButton(
              onPressed: withHaptic(onDelete),
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline, size: 20),
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

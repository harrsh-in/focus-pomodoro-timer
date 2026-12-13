import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../../timer/presentation/widgets/tag_selector_sheet.dart';
import '../../data/stats_repository.dart';

class SessionHistoryTile extends StatelessWidget {
  const SessionHistoryTile({
    super.key,
    required this.entry,
    required this.onDelete,
  });

  final HistoryEntry entry;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    final end = DateTime.fromMillisecondsSinceEpoch(entry.completedAtMs);
    final start = end.subtract(Duration(seconds: entry.durationSec));
    final localizations = MaterialLocalizations.of(context);
    final use24h = MediaQuery.alwaysUse24HourFormatOf(context);
    String time(DateTime t) => localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(t),
      alwaysUse24HourFormat: use24h,
    );
    final tagColor = entry.tagColorHex;

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Row(
        children: [
          SizedBox(
            width: 16,
            child: tagColor == null
                ? null
                : Align(
                    alignment: Alignment.centerLeft,
                    child: TagDot(color: AppColors.of(context).tag(tagColor)),
                  ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.tagName ?? 'No tag',
                  style: type.bodyPrimary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${time(start)} – ${time(end)}',
                  style: type.bodySecondary.copyWith(
                    fontFeatures: AppTypography.tabularFigures,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatDuration(Duration(seconds: entry.durationSec)),
            style: type.bodyPrimary.copyWith(
              fontFeatures: AppTypography.tabularFigures,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox.square(
            dimension: AppTheme.minTouchTarget,
            child: IconButton(
              onPressed: onDelete,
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

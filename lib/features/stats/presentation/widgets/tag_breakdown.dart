import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/tag_dot.dart';
import '../../domain/stats_models.dart';

class TagBreakdown extends StatelessWidget {
  const TagBreakdown({super.key, required this.totals});

  final List<TagTotal> totals;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    final total = totals.fold<int>(0, (sum, tag) => sum + tag.focusSec);
    Color colorOf(TagTotal tag) => switch (tag.colorHex) {
      final colorHex? => colors.tag(colorHex),
      null => colors.borderInteractive,
    };
    // Rounded per tag; may not sum to exactly 100.
    int percentOf(TagTotal tag) => (tag.focusSec * 100 / total).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('BY TAG', bottomPadding: 12),
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 8,
              child: Row(
                // Childless ColoredBox takes the smallest height it is allowed; stretch makes each segment fill the 8dp strip.
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final tag in totals)
                    Expanded(
                      flex: tag.focusSec,
                      child: ColoredBox(color: colorOf(tag)),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            for (final tag in totals)
              Semantics(
                label: '${tag.name}: ${percentOf(tag)} percent',
                excludeSemantics: true,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TagDot(color: colorOf(tag)),
                    const SizedBox(width: 6),
                    Text(tag.name, style: type.bodySecondary),
                    const SizedBox(width: 4),
                    Text(
                      '${percentOf(tag)}%',
                      style: type.bodySecondary.copyWith(
                        color: colors.textPrimary,
                        fontFeatures: AppTypography.tabularFigures,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

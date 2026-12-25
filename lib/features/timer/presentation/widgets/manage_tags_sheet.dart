import 'package:material_ui/material_ui.dart';

import '../../../../core/domain/timer_models.dart';
import '../../../../core/platform/haptics.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/list_sheet.dart';
import '../../../../core/widgets/tag_dot.dart';
import '../timer_controller.dart';
import 'tag_dialog.dart';

// Rename and recolour sheet: one row per tag with edit and delete.
class ManageTagsSheet extends StatelessWidget {
  const ManageTagsSheet({super.key, required this.controller});

  final TimerController controller;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    return ListSheet(
      title: 'MANAGE TAGS',
      listenable: controller,
      rows: (context) => [
        for (final tag in controller.tags)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTheme.minRowHeight),
            child: Padding(
              padding: const EdgeInsets.only(
                left: AppTheme.screenPadding,
                right: 8,
              ),
              child: Row(
                children: [
                  TagDot(color: colors.tag(tag.colorHex)),
                  const SizedBox(width: 16),
                  Expanded(child: Text(tag.name, style: type.bodyPrimary)),
                  IconButton(
                    onPressed: withHaptic(
                      () => showDialog<WorkTag>(
                        context: context,
                        builder: (_) =>
                            TagDialog(controller: controller, tag: tag),
                      ),
                    ),
                    tooltip: 'Edit ${tag.name}',
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    color: colors.textSecondary,
                  ),
                  IconButton(
                    onPressed: withHaptic(() => _confirmDelete(context, tag)),
                    tooltip: 'Delete ${tag.name}',
                    icon: const Icon(Icons.delete_outline, size: 20),
                    color: colors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _confirmDelete(BuildContext context, WorkTag tag) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete tag "${tag.name}"?',
      message: 'Sessions logged with it stay in your history as "No tag".',
      cancelLabel: 'Keep',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (confirmed) await controller.deleteTag(tag.id);
  }
}

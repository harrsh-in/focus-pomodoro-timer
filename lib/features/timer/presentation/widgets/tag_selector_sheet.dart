import 'package:material_ui/material_ui.dart';

import '../../../../core/domain/timer_models.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/list_sheet.dart';
import '../../../../core/widgets/tag_dot.dart';
import '../timer_controller.dart';
import 'manage_tags_sheet.dart';
import 'tag_dialog.dart';
import 'tag_sheet_row.dart';

Future<void> showTagSelectorSheet(
  BuildContext context,
  TimerController controller,
) async {
  // The sheet pops with true to ask for the manage sheet, which opens from here because the first sheet's own context is gone by then.
  final manage = await showListSheet<bool>(
    context,
    (context) => _TagSelectorSheet(controller: controller),
  );
  if ((manage ?? false) && context.mounted) {
    await showListSheet<void>(
      context,
      (context) => ManageTagsSheet(controller: controller),
    );
  }
}

// Selects [tagId] and closes the sheet. A paused focus with time run is saved under the old tag and a new session waits with the new tag, so the user is told first.
Future<void> _chooseTag(
  BuildContext context,
  TimerController controller,
  String? tagId,
) async {
  final focusTime = controller.startedFocusTime;
  if (focusTime == null || !controller.tagChangeSavesSession(tagId)) {
    await controller.selectTag(tagId);
  } else {
    String nameOf(String? id) => controller.tags
        .where((tag) => tag.id == id)
        .map((tag) => tag.name)
        .followedBy(const ['No tag'])
        .first;
    final confirmed = await confirmDialog(
      context,
      title: 'Switch to ${nameOf(tagId)}?',
      message:
          'Your ${formatDuration(focusTime)} session will be saved with ${nameOf(controller.state.activeTagId)}. A new session is ready with ${nameOf(tagId)}.',
      cancelLabel: 'Cancel',
      confirmLabel: 'Switch',
    );
    if (!confirmed) return;
    await controller.selectTagAndSplit(tagId);
  }
  if (context.mounted) Navigator.of(context).pop();
}

class _TagSelectorSheet extends StatelessWidget {
  const _TagSelectorSheet({required this.controller});

  final TimerController controller;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return ListSheet(
      title: 'TAG',
      listenable: controller,
      rows: (context) => [
        TagSheetRow(
          leading: Icon(
            Icons.label_off_outlined,
            size: 20,
            color: colors.textSecondary,
          ),
          label: 'No tag',
          selected: controller.state.activeTagId == null,
          onTap: () => _chooseTag(context, controller, null),
        ),
        for (final tag in controller.tags)
          TagSheetRow(
            leading: TagDot(color: colors.tag(tag.colorHex)),
            label: tag.name,
            selected: tag.id == controller.state.activeTagId,
            onTap: () => _chooseTag(context, controller, tag.id),
          ),
        TagSheetRow(
          leading: Icon(Icons.add, size: 20, color: colors.textSecondary),
          label: 'New Tag',
          selected: false,
          onTap: () async {
            final created = await showDialog<WorkTag>(
              context: context,
              builder: (_) => TagDialog(controller: controller),
            );
            if (created != null && context.mounted) {
              await _chooseTag(context, controller, created.id);
            }
          },
        ),
        TagSheetRow(
          leading: Icon(
            Icons.edit_outlined,
            size: 20,
            color: colors.textSecondary,
          ),
          label: 'Manage Tags',
          selected: false,
          onTap: () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'dialog_frame.dart';

// Two-button confirmation, with an optional [footer] below the message. Returns true only when the user taps [confirmLabel]; a [destructive] confirm button uses the danger colour.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  Widget? footer,
  required String cancelLabel,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => DialogFrame(
      title: title,
      cancelLabel: cancelLabel,
      confirmLabel: confirmLabel,
      confirmColor: destructive ? AppColors.of(context).statusDanger : null,
      onConfirm: () => Navigator.of(context).pop(true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message, style: AppTypography.of(context).bodyPrimary),
          ?footer,
        ],
      ),
    ),
  );
  return confirmed ?? false;
}

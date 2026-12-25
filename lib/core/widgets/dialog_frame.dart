import 'package:material_ui/material_ui.dart';

import '../platform/haptics.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';

// Every dialog of the app: a centered title, [child], then Cancel and the main action side by side, split by hairlines.
class DialogFrame extends StatelessWidget {
  const DialogFrame({
    super.key,
    required this.title,
    required this.child,
    this.cancelLabel = 'Cancel',
    required this.confirmLabel,
    this.confirmColor,
    required this.onConfirm,
  });

  final String title;
  final Widget child;
  final String cancelLabel;
  final String confirmLabel;

  // Defaults to the text colour.
  final Color? confirmColor;
  final VoidCallback? onConfirm;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    Widget action(String label, Color color, VoidCallback? onPressed) =>
        Expanded(
          child: TextButton(
            style: TextButton.styleFrom(
              foregroundColor: color,
              disabledForegroundColor: colors.textMuted,
              textStyle: Theme.of(context).textTheme.bodyLarge,
              minimumSize: const Size.fromHeight(AppTheme.minRowHeight),
              shape: const RoundedRectangleBorder(),
            ),
            onPressed: withHaptic(onPressed),
            child: Text(label, textAlign: TextAlign.center),
          ),
        );

    return Dialog(
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppTheme.cardPadding),
            child: Semantics(
              header: true,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: AppTypography.of(context).bodyPrimary,
              ),
            ),
          ),
          const Divider(),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppTheme.cardPadding),
              child: child,
            ),
          ),
          const Divider(),
          IntrinsicHeight(
            child: Row(
              children: [
                action(
                  cancelLabel,
                  colors.textSecondary,
                  () => Navigator.of(context).pop(),
                ),
                const VerticalDivider(),
                action(
                  confirmLabel,
                  confirmColor ?? colors.textPrimary,
                  onConfirm,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

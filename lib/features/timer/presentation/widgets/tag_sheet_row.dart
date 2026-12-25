import 'package:material_ui/material_ui.dart';

import '../../../../core/platform/haptics.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';

// One choice or action in the tag sheet.
class TagSheetRow extends StatelessWidget {
  const TagSheetRow({
    super.key,
    required this.leading,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Widget leading;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: withHaptic(onTap),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTheme.minRowHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTheme.screenPadding,
            ),
            child: Row(
              children: [
                SizedBox(width: 20, child: Center(child: leading)),
                const SizedBox(width: 16),
                Expanded(child: Text(label, style: type.bodyPrimary)),
                if (selected) Icon(Icons.check, color: colors.textPrimary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

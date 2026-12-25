import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';

class ChoiceRow extends StatelessWidget {
  const ChoiceRow({
    super.key,
    required this.title,
    required this.current,
    required this.onTap,
  });

  final String title;
  final String current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    return ListTile(
      minTileHeight: AppTheme.minRowHeight,
      contentPadding: const EdgeInsets.only(left: 16, right: 12),
      title: Text(title, style: type.bodyPrimary),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(current, style: type.bodySecondary),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right, color: colors.textSecondary),
        ],
      ),
      onTap: onTap,
    );
  }
}

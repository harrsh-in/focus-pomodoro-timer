import 'package:material_ui/material_ui.dart';

import '../../../../core/platform/haptics.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/fade_on_change.dart';
import 'row_frame.dart';

// A row that opens a sheet, with the current choice on the right.
class ChoiceRow extends StatelessWidget {
  const ChoiceRow({
    super.key,
    required this.icon,
    required this.title,
    required this.current,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => RowFrame(
    child: ListTile(
      leading: Icon(icon, size: AppTheme.rowIconSize),
      title: Text(title),
      trailing: FadeOnChange(
        value: current,
        child: Text(current, style: AppTypography.of(context).bodyPrimary),
      ),
      onTap: withHaptic(onTap),
    ),
  );
}

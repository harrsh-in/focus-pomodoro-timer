import 'package:material_ui/material_ui.dart';

import '../../../../core/platform/haptics.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import 'row_frame.dart';

class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => RowFrame(
    child: SwitchListTile(
      secondary: Icon(icon, size: AppTheme.rowIconSize),
      title: Text(title),
      subtitle: switch (subtitle) {
        final subtitle? => Text(
          subtitle,
          style: AppTypography.of(context).bodySecondary,
        ),
        null => null,
      },
      value: value,
      onChanged: (value) {
        onChanged(value);
        // After the change, so turning Haptic Feedback on is felt.
        haptic();
      },
    ),
  );
}

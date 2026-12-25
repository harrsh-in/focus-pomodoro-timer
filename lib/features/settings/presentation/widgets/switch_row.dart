import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';

class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    final subtitle = this.subtitle;
    return SwitchListTile(
      value: value,
      onChanged: onChanged,
      title: Text(title, style: type.bodyPrimary),
      subtitle: subtitle == null
          ? null
          : Text(subtitle, style: type.bodySecondary),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      minTileHeight: AppTheme.minRowHeight,
    );
  }
}

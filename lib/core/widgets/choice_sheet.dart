import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import 'list_sheet.dart';

/// Bottom sheet that lists choices; a tap selects one.
class ChoiceSheet extends StatelessWidget {
  const ChoiceSheet({
    super.key,
    required this.title,
    required this.listenable,
    required this.choices,
    required this.selectedId,
    required this.onSelect,
    this.subtitleOf,
    this.note,
  });

  final String title;

  /// Rebuilds the sheet when the selection changes.
  final Listenable listenable;

  /// Ids mapped to display names, in list order.
  final Map<String, String> choices;
  final String Function() selectedId;
  final ValueChanged<String> onSelect;
  final String? Function(String id)? subtitleOf;
  final String? note;

  /// Opens a [ChoiceSheet] as a modal bottom sheet.
  static Future<void> show(BuildContext context, ChoiceSheet sheet) =>
      showListSheet<void>(context, (_) => sheet);

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    return ListSheet(
      title: title,
      listenable: listenable,
      rows: (context) {
        final selected = selectedId();
        return [
          for (final MapEntry(key: id, value: name) in choices.entries)
            _row(id, name, id == selected, colors, type),
          if (note != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.screenPadding,
                8,
                AppTheme.screenPadding,
                0,
              ),
              child: Text(note!, style: type.bodySecondary),
            ),
        ];
      },
    );
  }

  Widget _row(
    String id,
    String name,
    bool selected,
    AppColors colors,
    AppTypography type,
  ) {
    final subtitle = subtitleOf?.call(id);
    return ListTile(
      minTileHeight: 56,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppTheme.screenPadding,
      ),
      selected: selected,
      title: Text(name, style: type.bodyPrimary),
      subtitle: subtitle == null
          ? null
          : Text(subtitle, style: type.bodySecondary),
      trailing: selected ? Icon(Icons.check, color: colors.textPrimary) : null,
      onTap: () => onSelect(id),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../platform/haptics.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import 'list_sheet.dart';
import 'radio_dot.dart';

// Bottom sheet that lists choices; a tap selects one.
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

  // Rebuilds the sheet when the selection changes.
  final Listenable listenable;

  // Ids mapped to display names, in list order.
  final Map<String, String> choices;
  final String Function() selectedId;
  final ValueChanged<String> onSelect;
  final String? Function(String id)? subtitleOf;
  final String? note;

  // Opens a [ChoiceSheet] as a modal bottom sheet.
  static Future<void> show(BuildContext context, ChoiceSheet sheet) =>
      showListSheet<void>(context, (_) => sheet);

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    return ListSheet(
      title: title,
      listenable: listenable,
      rows: (context) {
        final selected = selectedId();
        return [
          for (final MapEntry(key: id, value: name) in choices.entries)
            ListTile(
              minTileHeight: AppTheme.minRowHeight,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppTheme.screenPadding,
              ),
              selected: id == selected,
              leading: RadioDot(selected: id == selected),
              title: Text(name, style: type.bodyPrimary),
              subtitle: switch (subtitleOf?.call(id)) {
                final subtitle? => Text(subtitle, style: type.bodySecondary),
                null => null,
              },
              onTap: withHaptic(() => onSelect(id)),
            ),
          if (note case final note?)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.screenPadding,
                8,
                AppTheme.screenPadding,
                0,
              ),
              child: Text(note, style: type.bodySecondary),
            ),
        ];
      },
    );
  }
}

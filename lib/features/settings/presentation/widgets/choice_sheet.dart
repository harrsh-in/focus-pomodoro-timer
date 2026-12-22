import 'package:material_ui/material_ui.dart';

import '../../../../core/platform/ambient_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../settings_controller.dart';

/// Bottom sheet that lists choices; a tap selects one (and previews it).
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

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    return SafeArea(
      // Scrolls on short phones; the sheet is opened scroll-controlled so
      // it may use up to this height.
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: ListenableBuilder(
          listenable: listenable,
          builder: (context, _) => ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  AppTheme.screenPadding,
                  0,
                  AppTheme.screenPadding,
                  8,
                ),
                child: Text(title, style: type.headingSection),
              ),
              for (final MapEntry(key: id, value: name) in choices.entries)
                ListTile(
                  minTileHeight: 56,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppTheme.screenPadding,
                  ),
                  selected: id == selectedId(),
                  title: Text(name, style: type.bodyPrimary),
                  subtitle: subtitleOf?.call(id) == null
                      ? null
                      : Text(subtitleOf!(id)!, style: type.bodySecondary),
                  trailing: id == selectedId()
                      ? Icon(Icons.check, color: colors.textPrimary)
                      : null,
                  onTap: () => onSelect(id),
                ),
              if (note != null)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    AppTheme.screenPadding,
                    8,
                    AppTheme.screenPadding,
                    0,
                  ),
                  child: Text(note!, style: type.bodySecondary),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

/// The focus sound picker, shared by Settings and the Timer screen.
Future<void> showAmbientSheet(
  BuildContext context,
  SettingsController controller,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (_) => ChoiceSheet(
    title: 'BACKGROUND SOUND',
    listenable: controller,
    choices: AmbientService.sounds,
    selectedId: () => controller.settings.ambientId,
    onSelect: controller.selectAmbient,
    subtitleOf: (id) =>
        id == AmbientService.noneId ? null : 'Tap to select and preview',
    note:
        'Plays during focus, also with the screen off. '
        'Pauses other audio.',
  ),
);

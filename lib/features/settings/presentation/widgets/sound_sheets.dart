import 'package:material_ui/material_ui.dart';

import '../../../../core/platform/ambient_service.dart';
import '../../../../core/platform/audio_service.dart';
import '../../../../core/platform/sound_ids.dart';
import '../../../../core/widgets/choice_sheet.dart';
import '../settings_controller.dart';

const _previewSubtitle = 'Tap to select and preview';

/// The completion chime picker.
Future<void> showChimeSheet(
  BuildContext context,
  SettingsController controller,
) => ChoiceSheet.show(
  context,
  ChoiceSheet(
    title: 'COMPLETION CHIME',
    listenable: controller,
    choices: AudioService.chimes,
    selectedId: () => controller.settings.chimeId,
    onSelect: controller.selectChime,
    subtitleOf: (id) => id == noSoundId ? null : _previewSubtitle,
  ),
);

/// The focus sound picker, shared by Settings and the Timer screen.
Future<void> showAmbientSheet(
  BuildContext context,
  SettingsController controller,
) => ChoiceSheet.show(
  context,
  ChoiceSheet(
    title: 'BACKGROUND SOUND',
    listenable: controller,
    choices: AmbientService.sounds,
    selectedId: () => controller.settings.ambientId,
    onSelect: controller.selectAmbient,
    subtitleOf: (id) => id == noSoundId ? null : _previewSubtitle,
    note:
        'Plays during focus, also with the screen off. '
        'Pauses other audio.',
  ),
);

import 'package:audioplayers/audioplayers.dart';

/// Plays the bundled completion chimes.
class AudioService {
  AudioService({AudioPlayer? player}) : _player = player ?? AudioPlayer();

  static const noneChimeId = 'none';

  /// Chime ids mapped to display names, in settings order.
  static const chimes = {
    'soft_bell': 'Soft Bell',
    'woodblock': 'Woodblock',
    'digital_pulse': 'Digital Pulse',
    noneChimeId: 'None',
  };

  final AudioPlayer _player;
  bool _configured = false;

  Future<void> playChime(String chimeId) async {
    if (chimeId == noneChimeId || !chimes.containsKey(chimeId)) return;
    if (!_configured) {
      // Notification usage follows the ringer mode, and transient ducking
      // lowers music briefly instead of stopping it.
      await _player.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.notificationEvent,
            audioFocus: AndroidAudioFocus.gainTransientMayDuck,
          ),
        ),
      );
      _configured = true;
    }
    await _player.stop();
    await _player.play(AssetSource('sounds/$chimeId.wav'));
  }

  Future<void> dispose() => _player.dispose();
}

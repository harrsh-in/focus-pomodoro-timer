import 'package:flutter/services.dart';

/// The looping focus sound. Playback lives in a native foreground service
/// (AmbientSoundService.kt) so it continues with the screen off or the app
/// swiped away, and ends by itself when the interval does.
///
/// The sounds are recordings supplied by the owner (CC0 or owned), cut to a
/// loop, crossfaded at the seam, levelled to about -23 LUFS and encoded as
/// mono Opus in Ogg in android/app/src/main/res/raw/`ambient_` plus the id:
/// rain, stream, forest (birds) and wind.
class AmbientService {
  static const _channel = MethodChannel('com.harrsh.pomodoroapp/ambient');

  static const noneId = 'none';

  /// Sound ids mapped to display names, in settings order.
  static const sounds = {
    'rain': 'Rain',
    'stream': 'Stream',
    'forest': 'Forest',
    'wind': 'Wind',
    noneId: 'None',
  };

  /// Plays [soundId] until [endsAtEpochMs], or stops when either is null.
  /// Safe to call again with the same values: the native side ignores
  /// repeats. [title] is the progress notification text the service shows.
  Future<void> sync({
    required String? soundId,
    required int volume,
    required int? endsAtEpochMs,
    required String title,
  }) => _channel.invokeMethod<void>('sync', {
    'soundId': soundId,
    'volume': volume,
    'endsAtEpochMs': endsAtEpochMs,
    'title': title,
  });

  /// Plays a few seconds of [soundId], unless the service is already playing.
  Future<void> preview(String soundId, int volume) {
    if (soundId == noneId) return Future.value();
    return _channel.invokeMethod<void>('preview', {
      'soundId': soundId,
      'volume': volume,
    });
  }
}

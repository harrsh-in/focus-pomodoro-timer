import 'package:flutter/services.dart';

/// The looping focus sound. Playback lives in a native foreground service
/// (AmbientSoundService.kt) so it continues with the screen off or the app
/// swiped away, and ends by itself when the interval does.
///
/// The sounds are CC0 recordings from freesound.org, trimmed, looped at the
/// seam and encoded as mono OGG in android/app/src/main/res/raw/`ambient_` plus the id:
///   rain         deadrobotmusic, "Looping Rain On Skylight Foley Texture"
///                https://freesound.org/people/deadrobotmusic/sounds/663947/
///   stream       VKProduktion, "Creek 06 (loop)"
///                https://freesound.org/people/VKProduktion/sounds/231536/
///   forest       VKProduktion, "Forest_Birds (loop) 02"
///                https://freesound.org/people/VKProduktion/sounds/231537/
///   brown_noise  georgedyer, "01 Brown Noise"
///                https://freesound.org/s/171552/
class AmbientService {
  static const _channel = MethodChannel('com.harrsh.pomodoroapp/ambient');

  static const noneId = 'none';

  /// Sound ids mapped to display names, in settings order.
  static const sounds = {
    'rain': 'Rain',
    'stream': 'Stream',
    'forest': 'Forest',
    'brown_noise': 'Brown Noise',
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

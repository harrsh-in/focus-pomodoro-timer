import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/core/platform/audio_service.dart';

class _FakePlayer extends Fake implements AudioPlayer {
  final calls = <String>[];

  @override
  Future<void> setAudioContext(AudioContext audioContext) async =>
      calls.add('context');

  @override
  Future<void> stop() async => calls.add('stop');

  @override
  Future<void> play(
    Source source, {
    double? volume,
    double? balance,
    AudioContext? ctx,
    Duration? position,
    PlayerMode? mode,
  }) async => calls.add('play ${(source as AssetSource).path}');

  @override
  Future<void> dispose() async => calls.add('dispose');
}

void main() {
  test('sets the audio context once and skips None and unknown ids', () async {
    final player = _FakePlayer();
    final service = AudioService(player: player);
    for (final chimeId in ['none', 'missing', 'woodblock', 'soft_bell']) {
      await service.playChime(chimeId);
    }
    await service.dispose();
    expect(player.calls, [
      'context',
      'stop',
      'play sounds/woodblock.wav',
      'stop',
      'play sounds/soft_bell.wav',
      'dispose',
    ]);
  });
}

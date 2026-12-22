import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/platform/ambient_service.dart';
import '../../../core/platform/audio_service.dart';
import '../../../core/platform/notification_service.dart';
import '../../../core/platform/wakelock_service.dart';
import '../../../core/utils/id_generator.dart';
import '../data/tag_repository.dart';
import '../data/timer_snapshot_repository.dart';
import '../domain/pomodoro_state_machine.dart';
import '../domain/timer_models.dart';

/// Coordinates the state machine with persistence, the UI ticker and
/// platform effects (alarm notification, chime, haptics, wakelock).
class TimerController extends ChangeNotifier {
  TimerController({
    required this._snapshotRepository,
    required this._tagRepository,
    required this._notifications,
    required this._audio,
    required this._ambient,
    required this._wakelock,
    TimerSettings settings = const TimerSettings(),
    DateTime Function()? clock,
  }) : _machine = PomodoroStateMachine(settings),
       _clock = clock ?? DateTime.now;

  static const _tickInterval = Duration(milliseconds: 200);

  /// Completions older than this were already signalled by the notification
  /// (or happened while the app was closed), so they get no chime.
  static const _freshCompletionMs = 2000;

  final TimerSnapshotRepository _snapshotRepository;
  final TagRepository _tagRepository;
  final NotificationService _notifications;
  final AudioService _audio;
  final AmbientService _ambient;
  final WakelockService _wakelock;
  final DateTime Function() _clock;
  final _announcements = StreamController<String>.broadcast();
  final _sessionRecorded = StreamController<void>.broadcast();

  PomodoroStateMachine _machine;
  late TimerState _state;
  List<WorkTag> _tags = const [];
  Timer? _ticker;
  AppLifecycleListener? _lifecycleListener;
  bool _isVisible = true;
  int? _lastShownSecond;
  (int?, int?) _alarmsScheduled = (null, null);

  /// Last posted in-progress notification, so unchanged states are not
  /// reposted on every visibility change.
  (String, int?, int?)? _shownProgress;

  TimerState get state => _state;
  List<WorkTag> get tags => _tags;
  TimerSettings get settings => _machine.settings;

  /// State-change messages for screen readers. Never emitted per tick.
  Stream<String> get announcements => _announcements.stream;

  /// Fires once a finished interval is saved, so readers can reload.
  Stream<void> get sessionRecorded => _sessionRecorded.stream;

  WorkTag? get activeTag {
    for (final tag in _tags) {
      if (tag.id == _state.activeTagId) return tag;
    }
    return null;
  }

  /// A completed state already holds the next interval, so it displays that
  /// interval at full length, ready to start.
  int get displayRemainingMs => _state.status == TimerStatus.completed
      ? _state.plannedDurationMs
      : _state.remainingMsAt(_nowMs);

  double get displayProgress =>
      _state.status == TimerStatus.completed ? 0 : _state.progressAt(_nowMs);

  /// True when the current interval shows its full length (nothing used
  /// yet), so Reset means starting the rounds over instead.
  bool get isAtIntervalStart =>
      _state.status == TimerStatus.idle ||
      _state.status == TimerStatus.completed;

  bool get canReset =>
      !isAtIntervalStart ||
      _state.currentRound != 1 ||
      _state.sessionType != SessionType.focus;

  int get _nowMs => _clock().millisecondsSinceEpoch;

  Future<void> init() async {
    _tags = await _tagRepository.getAll();
    final saved = await _snapshotRepository.load();
    if (saved == null) {
      _state = TimerState.initial(
        settings: settings,
        defaultTagId: _tags.isEmpty ? null : _tags.first.id,
      );
      await _snapshotRepository.save(_state);
    } else {
      _state = saved;
    }
    // An alarm left by a previous process is stale: the app is visible now.
    unawaited(_notifications.cancelCompletion());
    // Recreated below from the restored state.
    unawaited(_notifications.cancelProgress());
    // Records and advances intervals that finished while the app was dead.
    await _tick();
    _syncRuntime();
    _lifecycleListener = AppLifecycleListener(
      onShow: () {
        _isVisible = true;
        _tick();
        _syncRuntime();
      },
      onHide: () {
        _isVisible = false;
        _syncRuntime();
      },
    );
  }

  Future<void> startOrResume() {
    final wasPaused = _state.status == TimerStatus.paused;
    if (_state.status != TimerStatus.running) {
      // Asked in context on the first Start, never at launch. The progress
      // notification posted before the answer is dropped, so post it again.
      unawaited(
        _notifications.requestPermissionOnce().then((_) {
          _shownProgress = null;
          _syncProgress();
        }),
      );
      // The previous completion notification is no longer relevant.
      unawaited(_notifications.cancelCompletion());
      _tapHaptic();
    }
    final result = _machine.startOrResume(_state, _nowMs);
    final label = _typeLabel(result.nextState.sessionType);
    return _apply(
      result,
      announcement: wasPaused ? '$label timer resumed' : '$label timer started',
    );
  }

  Future<void> pause() {
    _tapHaptic();
    return _apply(
      _machine.pause(_state, _nowMs),
      announcement: '${_typeLabel(_state.sessionType)} timer paused',
    );
  }

  Future<void> reset() {
    _tapHaptic();
    final now = _clock();
    return _apply(
      _machine.reset(
        _state,
        now.millisecondsSinceEpoch,
        now,
        idGenerator: generateId,
      ),
      announcement: '${_typeLabel(_state.sessionType)} timer reset',
    );
  }

  Future<void> resetRounds() {
    _tapHaptic();
    final now = _clock();
    return _apply(
      _machine.resetRounds(
        _state,
        now.millisecondsSinceEpoch,
        now,
        idGenerator: generateId,
      ),
      announcement: 'Started over from round 1',
    );
  }

  /// Time run in the current interval if it is a started focus, else null.
  /// A skip throws this time away, so the screen tells the user.
  Duration? get startedFocusTime {
    final started =
        _state.status == TimerStatus.running ||
        _state.status == TimerStatus.paused;
    if (_state.sessionType != SessionType.focus || !started) return null;
    return Duration(
      milliseconds: _state.plannedDurationMs - _state.remainingMsAt(_nowMs),
    );
  }

  Future<void> skip() {
    _tapHaptic();
    final now = _clock();
    final result = _machine.skip(
      _state,
      now.millisecondsSinceEpoch,
      now,
      idGenerator: generateId,
    );
    final next = result.nextState;
    final verb = next.status == TimerStatus.running ? 'started' : 'ready';
    return _apply(
      result,
      announcement: 'Skipped. ${_typeLabel(next.sessionType)} timer $verb',
    );
  }

  Future<void> selectSessionType(SessionType type) {
    if (type == _state.sessionType && _state.status == TimerStatus.idle) {
      return Future.value();
    }
    final now = _clock();
    return _apply(
      _machine.selectSessionType(
        _state,
        type,
        now.millisecondsSinceEpoch,
        now,
        idGenerator: generateId,
      ),
      announcement: '${_typeLabel(type)} selected',
    );
  }

  Future<void> selectTag(String? tagId) =>
      _apply(_machine.selectTag(_state, tagId));

  /// Creates a custom tag and makes it active. Throws
  /// [DuplicateTagNameException] when the name is taken.
  Future<WorkTag> createTag({
    required String name,
    required int colorHex,
  }) async {
    final tag = await _tagRepository.create(name: name, colorHex: colorHex);
    _tags = [..._tags, tag];
    await selectTag(tag.id);
    return tag;
  }

  /// Renames and recolours a tag. Throws [DuplicateTagNameException] when
  /// another tag has the name.
  Future<WorkTag> updateTag(
    String id, {
    required String name,
    required int colorHex,
  }) async {
    final tag = await _tagRepository.update(id, name: name, colorHex: colorHex);
    _tags = [for (final t in _tags) t.id == id ? tag : t];
    notifyListeners();
    return tag;
  }

  /// Deletes a tag. If it was the active one, the first remaining tag
  /// becomes active, or none when it was the last.
  Future<void> deleteTag(String id) async {
    await _tagRepository.delete(id);
    _tags = [
      for (final t in _tags)
        if (t.id != id) t,
    ];
    if (_state.activeTagId == id) {
      await selectTag(_tags.isEmpty ? null : _tags.first.id);
    } else {
      notifyListeners();
    }
  }

  /// Applies new settings. Idle and completed states show a full interval,
  /// so they pick up new durations now; a running or paused interval keeps
  /// its length and the next interval uses the new settings.
  Future<void> updateSettings(TimerSettings next) {
    _machine = PomodoroStateMachine(next);
    if (_state.status == TimerStatus.idle ||
        _state.status == TimerStatus.completed) {
      final now = _clock();
      final reset = _machine
          .reset(
            _state,
            now.millisecondsSinceEpoch,
            now,
            idGenerator: generateId,
          )
          .nextState;
      final rounds = next.roundsBeforeLongBreak;
      return _apply(
        PomodoroMachineResult(
          nextState: reset.copyWith(
            currentRound: reset.currentRound.clamp(1, rounds),
          ),
        ),
      );
    }
    _syncRuntime();
    notifyListeners();
    return Future.value();
  }

  Future<void> _apply(PomodoroMachineResult result, {String? announcement}) {
    if (identical(result.nextState, _state)) return Future.value();
    _state = result.nextState;
    _lastShownSecond = null;
    _syncRuntime();
    notifyListeners();
    if (announcement != null) _announcements.add(announcement);
    final saved = _snapshotRepository.save(
      _state,
      completedSession: result.sessionToPersist,
    );
    if (result.sessionToPersist == null) return saved;
    return saved.then((_) {
      if (!_sessionRecorded.isClosed) _sessionRecorded.add(null);
    });
  }

  Future<void> _tick() {
    final now = _clock();
    final result = _machine.onTickOrAlarm(
      _state,
      now.millisecondsSinceEpoch,
      now,
      idGenerator: generateId,
    );
    final completed = result.sessionToPersist;
    if (completed != null) {
      final isFresh =
          now.millisecondsSinceEpoch - completed.completedAtMs <
          _freshCompletionMs;
      if (isFresh) unawaited(_signalCompletion(_completionMessage(_state)));
      return _apply(
        result,
        announcement: '${_typeLabel(completed.sessionType)} session complete',
      );
    }
    final shownSecond = (displayRemainingMs / 1000).ceil();
    if (shownSecond != _lastShownSecond) {
      _lastShownSecond = shownSecond;
      notifyListeners();
    }
    return Future.value();
  }

  /// Derives ticker, wakelock and alarm from the current state. The alarm
  /// exists only while the app is hidden; when visible, the ticker detects
  /// completion and plays the chime instead.
  void _syncRuntime() {
    final isRunning = _state.status == TimerStatus.running;
    final shouldTick = _isVisible && isRunning;
    if (shouldTick && _ticker == null) {
      _ticker = Timer.periodic(_tickInterval, (_) => _tick());
    } else if (!shouldTick) {
      _ticker?.cancel();
      _ticker = null;
    }

    unawaited(_wakelock.setEnabled(shouldTick && settings.keepScreenAwake));
    // The sound plays whenever a focus interval runs, visible or not: the
    // native service stops itself at the end time. Sent before the progress
    // notification so a stop is handled first.
    final playing =
        isRunning &&
        _state.sessionType == SessionType.focus &&
        settings.ambientId != AmbientService.noneId;
    unawaited(
      _ambient.sync(
        soundId: playing ? settings.ambientId : null,
        volume: settings.ambientVolume,
        endsAtEpochMs: playing ? _state.targetEndEpochMs : null,
        title: _progressTitle(_state),
      ),
    );
    _syncProgress();

    final alarmAt = !_isVisible && isRunning ? _state.targetEndEpochMs : null;
    // With auto-start, the next interval runs on its own: a second alarm
    // tells the user when that one ends.
    final chained = alarmAt == null ? null : _machine.chainedInterval(_state);
    if ((alarmAt, chained?.endEpochMs) == _alarmsScheduled) return;
    _alarmsScheduled = (alarmAt, chained?.endEpochMs);
    if (alarmAt == null) {
      unawaited(_notifications.cancelCompletion());
      return;
    }
    _scheduleAlarm(alarmAt, _completionMessage(_state), chained: false);
    if (chained == null) {
      unawaited(_notifications.cancelChained());
    } else {
      _scheduleAlarm(
        chained.endEpochMs,
        _completionMessage(chained.next),
        chained: true,
      );
    }
  }

  void _scheduleAlarm(
    int atMs,
    (String, String) message, {
    required bool chained,
  }) {
    final (title, body) = message;
    unawaited(
      _notifications.scheduleCompletion(
        atEpochMs: atMs,
        title: title,
        body: body,
        chimeId: settings.chimeId,
        vibrate: settings.hapticsEnabled,
        chained: chained,
      ),
    );
  }

  /// Keeps the ongoing notification in step with a running or paused
  /// interval and removes it otherwise.
  void _syncProgress() {
    final progress = switch (_state.status) {
      TimerStatus.running => (
        _progressTitle(_state),
        _state.targetEndEpochMs,
        null,
      ),
      TimerStatus.paused => (
        _progressTitle(_state),
        null,
        _state.remainingMsWhenPaused,
      ),
      TimerStatus.idle || TimerStatus.completed => null,
    };
    if (progress == _shownProgress) return;
    _shownProgress = progress;
    if (progress == null) {
      unawaited(_notifications.cancelProgress());
    } else {
      final (title, endsAt, remaining) = progress;
      unawaited(
        _notifications.showProgress(
          title: title,
          endsAtEpochMs: endsAt,
          remainingMs: remaining,
        ),
      );
    }
  }

  static String _progressTitle(TimerState state) =>
      '${_typeLabel(state.sessionType)} · '
      'Round ${state.currentRound} of ${state.totalRounds}';

  static (String, String) _completionMessage(TimerState running) {
    if (running.sessionType != SessionType.focus) {
      return ('Break over', 'Ready for the next focus session.');
    }
    final next = running.currentRound >= running.totalRounds ? 'long' : 'short';
    return ('Focus session complete', 'Time for a $next break.');
  }

  /// The same notification as in the background, so sound and vibration are
  /// identical everywhere. Its channel vibrates even when the system's touch
  /// feedback is off, unlike HapticFeedback.
  Future<void> _signalCompletion((String, String) message) async {
    final (title, body) = message;
    final shown = await _notifications.showCompletion(
      title: title,
      body: body,
      chimeId: settings.chimeId,
      vibrate: settings.hapticsEnabled,
    );
    if (!shown) await _audio.playChime(settings.chimeId);
  }

  /// Button feedback; Android drops it when system touch feedback is off.
  void _tapHaptic() {
    if (settings.hapticsEnabled) unawaited(HapticFeedback.lightImpact());
  }

  static String _typeLabel(SessionType type) => switch (type) {
    SessionType.focus => 'Focus',
    SessionType.shortBreak => 'Short break',
    SessionType.longBreak => 'Long break',
  };

  @override
  void dispose() {
    _ticker?.cancel();
    _lifecycleListener?.dispose();
    _announcements.close();
    _sessionRecorded.close();
    super.dispose();
  }
}

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/platform/ambient_service.dart';
import '../../../core/platform/analytics_service.dart';
import '../../../core/platform/audio_service.dart';
import '../../../core/platform/notification_service.dart';
import '../../../core/platform/timer_widget_service.dart';
import '../../../core/platform/wakelock_service.dart';
import '../../../core/utils/id_generator.dart';
import '../data/tag_repository.dart';
import '../data/timer_snapshot_repository.dart';
import '../domain/pomodoro_state_machine.dart';
import '../domain/timer_models.dart';
import 'timer_effects.dart';

/// Coordinates the state machine with persistence and the UI ticker.
/// Platform effects (alarms, notifications, sound, wakelock) are in
/// [TimerEffects].
class TimerController extends ChangeNotifier {
  TimerController({
    required this._snapshotRepository,
    required this._tagRepository,
    required NotificationService notifications,
    required AudioService audio,
    required AmbientService ambient,
    required WakelockService wakelock,
    required TimerWidgetService widget,
    required this._analytics,
    TimerSettings settings = const TimerSettings(),
    DateTime Function()? clock,
  }) : _machine = PomodoroStateMachine(settings),
       _effects = TimerEffects(
         notifications: notifications,
         audio: audio,
         ambient: ambient,
         wakelock: wakelock,
         widget: widget,
       ),
       _clock = clock ?? DateTime.now;

  static const _tickInterval = Duration(milliseconds: 200);

  final TimerSnapshotRepository _snapshotRepository;
  final TagRepository _tagRepository;
  final TimerEffects _effects;
  final AnalyticsService _analytics;
  final DateTime Function() _clock;
  final _announcements = StreamController<String>.broadcast();
  final _sessionRecorded = StreamController<void>.broadcast();

  PomodoroStateMachine _machine;
  late TimerState _state;
  List<WorkTag> _tags = const [];
  Timer? _ticker;
  AppLifecycleListener? _lifecycleListener;
  bool _isVisible = true;
  bool _headless = false;
  bool _disposed = false;

  /// Whole seconds left, updated when the displayed second changes. Only the
  /// ring listens to it, so the rest of the screen is not rebuilt each second.
  final _seconds = ValueNotifier<int>(0);

  TimerState get state => _state;
  List<WorkTag> get tags => _tags;
  TimerSettings get settings => _machine.settings;

  /// State-change messages for screen readers. Never emitted per tick.
  Stream<String> get announcements => _announcements.stream;

  /// Fires once a finished interval is saved, so readers can reload.
  Stream<void> get sessionRecorded => _sessionRecorded.stream;

  /// Changes once per displayed second while the timer runs. [notifyListeners]
  /// is for everything else.
  Listenable get secondTicks => _seconds;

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

  /// With [headless] there is no screen: a widget or notification tap started
  /// the app only to apply an action. Nothing is shown, no ticker runs, and
  /// the alarms and notifications of the running process are kept.
  Future<void> init({bool headless = false}) async {
    _headless = headless;
    _tags = await _tagRepository.getAll();
    final saved = await _snapshotRepository.load();
    if (saved == null) {
      _state = TimerState.initial(
        settings: settings,
        defaultTagId: _tags.isEmpty ? null : _tags.first.id,
      );
      await _snapshotRepository.save(_state);
    } else {
      // A tag deleted since the snapshot was saved is no longer active.
      final tagGone =
          saved.activeTagId != null &&
          !_tags.any((t) => t.id == saved.activeTagId);
      _state = tagGone
          ? saved.copyWith(
              activeTagId: _tags.isEmpty ? null : _tags.first.id,
              clearTag: _tags.isEmpty,
            )
          : saved;
    }
    // Alarms and notifications left by a previous process are stale; the
    // ones that still apply are recreated below from the restored state.
    if (!headless) _effects.clearStale();
    // Records and advances intervals that finished while the app was dead.
    await _catchUp();
    // The app may have been hidden while init awaited.
    _isVisible =
        !headless &&
        switch (WidgetsBinding.instance.lifecycleState) {
          AppLifecycleState.hidden ||
          AppLifecycleState.paused ||
          AppLifecycleState.detached => false,
          _ => true,
        };
    // A headless run changes things only when it applies an action: syncing
    // the saved state first would flash the old state on the widget.
    if (headless) return;
    _syncRuntime();
    _lifecycleListener = AppLifecycleListener(
      onShow: () {
        _isVisible = true;
        _effects.onShown();
        unawaited(_catchUp());
        _syncRuntime();
      },
      onHide: () {
        _isVisible = false;
        _syncRuntime();
      },
    );
  }

  /// Applies a tap from the widget or the notification: `pause`, `resume`,
  /// `start`, or `tick` (an interval ended). An action that does not fit the
  /// state does nothing, so a stale widget or a double tap is harmless.
  /// [atMs] is when the user tapped. A run with no screen needs a second or
  /// more to start, and the time lost must not count: the widget showed the
  /// result at the tap time already.
  /// Returns false when the app must open instead: Start before the
  /// notification permission was asked, which only a screen can do.
  Future<bool> handleAction(String action, {int? atMs}) async {
    await _catchUp();
    switch (action) {
      case 'pause' when _state.status == TimerStatus.running:
        await pause(atMs: atMs);
      case 'resume' when _state.status == TimerStatus.paused:
        await startOrResume(atMs: atMs);
      case 'start' when isAtIntervalStart:
        if (!_effects.permissionAsked) return false;
        await startOrResume(atMs: atMs);
    }
    return true;
  }

  Future<void> startOrResume({int? atMs}) {
    final wasPaused = _state.status == TimerStatus.paused;
    if (_state.status != TimerStatus.running) {
      _effects.onStart(() => _state);
      _tapHaptic();
      _logTimer(wasPaused ? 'timer_resume' : 'timer_start');
    }
    final result = _machine.startOrResume(_state, atMs ?? _nowMs);
    final label = result.nextState.sessionType.label;
    return _apply(
      result,
      announcement: wasPaused ? '$label timer resumed' : '$label timer started',
    );
  }

  Future<void> pause({int? atMs}) {
    _tapHaptic();
    _logTimer('timer_pause');
    return _apply(
      _machine.pause(_state, atMs ?? _nowMs),
      announcement: '${_state.sessionType.label} timer paused',
    );
  }

  Future<void> reset() {
    _tapHaptic();
    _logTimer('timer_reset');
    final now = _clock();
    return _apply(
      _machine.reset(
        _state,
        now.millisecondsSinceEpoch,
        now,
        idGenerator: generateId,
      ),
      announcement: '${_state.sessionType.label} timer reset',
    );
  }

  Future<void> resetRounds() {
    _tapHaptic();
    _analytics.log('rounds_reset');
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
  /// A skip saves this time, so the screen tells the user.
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
    _logTimer('timer_skip');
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
      announcement: 'Skipped. ${next.sessionType.label} timer $verb',
    );
  }

  Future<void> selectSessionType(SessionType type) {
    if (type == _state.sessionType && _state.status == TimerStatus.idle) {
      return Future.value();
    }
    _analytics.log('session_type_select', {'type': type.name});
    final now = _clock();
    return _apply(
      _machine.selectSessionType(
        _state,
        type,
        now.millisecondsSinceEpoch,
        now,
        idGenerator: generateId,
      ),
      announcement: '${type.label} selected',
    );
  }

  /// The tag cannot change while the timer runs. Pause first.
  bool get isTagLocked => _state.status == TimerStatus.running;

  /// True when switching to [tagId] saves the session so far under the old
  /// tag and leaves a new one with [tagId]: a focus interval that has time
  /// run and is paused (see [selectTagAndSplit]). The caller asks first.
  /// Any other tag change just sets the tag with [selectTag].
  bool tagChangeSavesSession(String? tagId) =>
      tagId != _state.activeTagId &&
      _state.status == TimerStatus.paused &&
      _state.sessionType == SessionType.focus &&
      _state.intervalStartMs != null;

  Future<void> selectTag(String? tagId) =>
      isTagLocked ? Future.value() : _setTag(tagId);

  Future<void> _setTag(String? tagId) =>
      _apply(_machine.selectTag(_state, tagId));

  /// Saves the time run so far under the old tag and leaves a new full-length
  /// focus interval with [tagId], ready to start.
  Future<void> selectTagAndSplit(String? tagId) {
    final now = _clock();
    return _apply(
      _machine.splitForTag(
        _state,
        tagId,
        now.millisecondsSinceEpoch,
        now,
        idGenerator: generateId,
      ),
      announcement: 'Session saved. New focus timer ready',
    );
  }

  /// Creates a custom tag. It is not selected: the caller does that through
  /// [selectTag], or asks first when [tagChangeSavesSession]. Throws
  /// [DuplicateTagNameException] when the name is taken.
  Future<WorkTag> createTag({
    required String name,
    required int colorHex,
  }) async {
    final tag = await _tagRepository.create(name: name, colorHex: colorHex);
    _tags = [..._tags, tag];
    _analytics.log('tag_created');
    _notify();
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
    _notify();
    return tag;
  }

  /// Deletes a tag. If it was the active one, the first remaining tag
  /// becomes active, or none when it was the last. This changes the tag of
  /// an interval that has time run, because the old tag no longer exists.
  Future<void> deleteTag(String id) async {
    await _tagRepository.delete(id);
    _tags = [
      for (final t in _tags)
        if (t.id != id) t,
    ];
    if (_state.activeTagId == id) {
      await _setTag(_tags.isEmpty ? null : _tags.first.id);
    } else {
      _notify();
    }
  }

  /// Applies new settings. Idle and completed states show a full interval,
  /// so they pick up new durations now; a running or paused interval keeps
  /// its length and the next interval uses the new settings.
  Future<void> updateSettings(TimerSettings next) {
    final previous = settings;
    _machine = PomodoroStateMachine(next);
    // Only lengths and rounds change what an idle interval shows. Other
    // settings (sound, haptics, goal) must not rewrite the saved state.
    final shapeChanged =
        next.focusDuration != previous.focusDuration ||
        next.shortBreakDuration != previous.shortBreakDuration ||
        next.longBreakDuration != previous.longBreakDuration ||
        next.roundsBeforeLongBreak != previous.roundsBeforeLongBreak;
    if (shapeChanged &&
        (_state.status == TimerStatus.idle ||
            _state.status == TimerStatus.completed)) {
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
            // Only the length changed here, so the cycle goes on.
            cycleStartMs: _state.cycleStartMs,
          ),
        ),
      );
    }
    _syncRuntime();
    _notify();
    return Future.value();
  }

  Future<void> _apply(PomodoroMachineResult result, {String? announcement}) {
    if (identical(result.nextState, _state)) return Future.value();
    _state = result.nextState;
    _syncRuntime();
    _notify();
    if (announcement != null && !_announcements.isClosed) {
      _announcements.add(announcement);
    }
    final saved = _snapshotRepository.save(
      _state,
      completedSession: result.sessionToPersist,
    );
    if (result.sessionToPersist == null) return saved;
    return saved.then((_) {
      if (!_sessionRecorded.isClosed) _sessionRecorded.add(null);
    });
  }

  /// Ticks until no interval has run out. [_apply] sets the state at once, so
  /// the loop ends when a tick changes nothing. Auto-start stops at the end of
  /// a cycle, so it is short.
  Future<void> _catchUp() async {
    TimerState before;
    do {
      before = _state;
      await _tick();
    } while (!identical(before, _state));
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
      _analytics.log('session_complete', {'type': completed.sessionType.name});
      // Completions older than the alarm backstop were signalled by the alarm
      // (or happened while the app was closed), so they get no chime. A
      // headless run starts at the end time, when the alarm rings itself.
      final isFresh =
          !_headless &&
          now.millisecondsSinceEpoch - completed.completedAtMs <
              TimerEffects.alarmGraceMs;
      if (isFresh) unawaited(_effects.signalCompletion(_state, settings));
      return _apply(
        result,
        announcement: '${completed.sessionType.label} session complete',
      );
    }
    _seconds.value = (displayRemainingMs / 1000).ceil();
    return Future.value();
  }

  /// Starts or stops the ticker, and lets the platform effects follow the
  /// state. The ticker runs only while the app is visible and the timer runs.
  void _syncRuntime() {
    final shouldTick = _isVisible && _state.status == TimerStatus.running;
    if (shouldTick && _ticker == null) {
      _ticker = Timer.periodic(_tickInterval, (_) => _tick());
    } else if (!shouldTick) {
      _ticker?.cancel();
      _ticker = null;
    }
    _effects.sync(_state, _machine, visible: _isVisible);
  }

  /// Usage event for the current interval type. Never the tag.
  void _logTimer(String name) =>
      _analytics.log(name, {'type': _state.sessionType.name});

  /// Button feedback; Android drops it when system touch feedback is off.
  void _tapHaptic() {
    if (settings.hapticsEnabled && !_headless) {
      unawaited(HapticFeedback.lightImpact());
    }
  }

  /// Listeners are told only while the controller is alive: tag and settings
  /// calls finish after an await.
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    _lifecycleListener?.dispose();
    _seconds.dispose();
    _announcements.close();
    _sessionRecorded.close();
    super.dispose();
  }
}

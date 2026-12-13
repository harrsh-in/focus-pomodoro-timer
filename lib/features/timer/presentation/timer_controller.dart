import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/utils/id_generator.dart';
import '../data/tag_repository.dart';
import '../data/timer_snapshot_repository.dart';
import '../domain/pomodoro_state_machine.dart';
import '../domain/timer_models.dart';

/// Coordinates the state machine with persistence and the UI ticker.
class TimerController extends ChangeNotifier {
  TimerController({
    required this._snapshotRepository,
    required this._tagRepository,
    TimerSettings settings = const TimerSettings(),
    DateTime Function()? clock,
  }) : _machine = PomodoroStateMachine(settings),
       _clock = clock ?? DateTime.now;

  static const _tickInterval = Duration(milliseconds: 200);

  final TimerSnapshotRepository _snapshotRepository;
  final TagRepository _tagRepository;
  final DateTime Function() _clock;
  final _announcements = StreamController<String>.broadcast();

  final PomodoroStateMachine _machine;
  late TimerState _state;
  List<WorkTag> _tags = const [];
  Timer? _ticker;
  AppLifecycleListener? _lifecycleListener;
  bool _isVisible = true;
  int? _lastShownSecond;

  TimerState get state => _state;
  List<WorkTag> get tags => _tags;
  TimerSettings get settings => _machine.settings;

  /// State-change messages for screen readers. Never emitted per tick.
  Stream<String> get announcements => _announcements.stream;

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
    // Records and advances intervals that finished while the app was dead.
    await _tick();
    _syncTicker();
    _lifecycleListener = AppLifecycleListener(
      onShow: () {
        _isVisible = true;
        _tick();
        _syncTicker();
      },
      onHide: () {
        _isVisible = false;
        _syncTicker();
      },
    );
  }

  Future<void> startOrResume() {
    final wasPaused = _state.status == TimerStatus.paused;
    final result = _machine.startOrResume(_state, _nowMs);
    final label = _typeLabel(result.nextState.sessionType);
    return _apply(
      result,
      announcement: wasPaused ? '$label timer resumed' : '$label timer started',
    );
  }

  Future<void> pause() => _apply(
    _machine.pause(_state, _nowMs),
    announcement: '${_typeLabel(_state.sessionType)} timer paused',
  );

  Future<void> reset() => _apply(
    _machine.reset(_state),
    announcement: '${_typeLabel(_state.sessionType)} timer reset',
  );

  Future<void> skip() {
    final result = _machine.skip(_state, _nowMs);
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
    return _apply(
      _machine.selectSessionType(_state, type),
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

  Future<void> _apply(PomodoroMachineResult result, {String? announcement}) {
    if (identical(result.nextState, _state)) return Future.value();
    _state = result.nextState;
    _lastShownSecond = null;
    _syncTicker();
    notifyListeners();
    if (announcement != null) _announcements.add(announcement);
    return _snapshotRepository.save(
      _state,
      completedSession: result.sessionToPersist,
    );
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

  void _syncTicker() {
    final shouldTick = _isVisible && _state.status == TimerStatus.running;
    if (shouldTick && _ticker == null) {
      _ticker = Timer.periodic(_tickInterval, (_) => _tick());
    } else if (!shouldTick) {
      _ticker?.cancel();
      _ticker = null;
    }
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
    super.dispose();
  }
}

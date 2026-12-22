import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/platform/ambient_service.dart';
import '../../../core/platform/audio_service.dart';
import '../../../core/platform/notification_service.dart';
import '../../../core/platform/sound_ids.dart';
import '../../../core/platform/timer_widget_service.dart';
import '../../../core/platform/wakelock_service.dart';
import '../domain/pomodoro_state_machine.dart';
import '../domain/timer_models.dart';

/// Everything the timer does outside the app: screen wakelock, focus sound,
/// the in-progress notification, completion alarms and the completion chime.
/// It remembers what it last sent, so calling [sync] again with an unchanged
/// state does nothing.
class TimerEffects {
  TimerEffects({
    required this._notifications,
    required this._audio,
    required this._ambient,
    required this._wakelock,
    required this._widget,
  });

  final NotificationService _notifications;
  final AudioService _audio;
  final AmbientService _ambient;
  final WakelockService _wakelock;
  final TimerWidgetService _widget;

  /// While the app is visible the ticker signals the end itself. The alarm is
  /// still set, this long after the end, as a backstop: it rings only if the
  /// app dies first (for example its activity is destroyed right after it is
  /// hidden). On hide it moves to the exact end.
  static const alarmGraceMs = 3000;

  /// Alarm times and the settings in their text and channel; null when none
  /// are set.
  (int, int?, String, bool, int)? _alarmsSet;

  /// End of the interval whose exact alarm was set for that end while hidden.
  /// It has rung, so the app does not signal it again.
  int? _exactAlarmEnd;

  /// Last call sent to the ambient sound service.
  (String?, int, int?, String)? _ambientSent;

  /// Last posted in-progress notification, so unchanged states are not
  /// reposted on every visibility change.
  (String, int?, int?)? _shownProgress;

  /// Last state sent to the home screen widget.
  (String, String, int?, int?, bool)? _widgetSent;

  /// True once the notification permission prompts were shown.
  bool get permissionAsked => _notifications.permissionAsked;

  /// The app just started: an alarm or notification left by a previous
  /// process is stale, because the app is visible now.
  void clearStale() {
    unawaited(_notifications.cancelCompletion());
    unawaited(_notifications.cancelProgress());
  }

  /// The app is visible again. The sound service may have stopped while it
  /// was hidden (another app took audio), so the next [sync] resends it.
  /// Alarms set while hidden may have rung; their notifications are stale
  /// now, and the next [sync] sets the alarms again (and picks up an
  /// exact-alarm permission granted in Settings meanwhile).
  void onShown() {
    _ambientSent = null;
    if (_alarmsSet == null) return;
    _alarmsSet = null;
    unawaited(_notifications.cancelCompletion());
  }

  /// First Start: asks for notification permission in context, never at
  /// launch. A progress notification posted before the answer is dropped, so
  /// it is posted again from [state] afterwards. The previous completion
  /// notification is no longer relevant either.
  void onStart(TimerState Function() state) {
    unawaited(
      _notifications.requestPermissionOnce().then((_) {
        _shownProgress = null;
        _syncProgress(state());
      }),
    );
    unawaited(_notifications.cancelCompletion());
  }

  /// Derives wakelock, focus sound, in-progress notification and alarms from
  /// [state]. Alarms are set whenever an interval runs; while visible they are
  /// [alarmGraceMs] late as a backstop and the ticker signals instead.
  void sync(
    TimerState state,
    PomodoroStateMachine machine, {
    required bool visible,
  }) {
    final settings = machine.settings;
    final isRunning = state.status == TimerStatus.running;
    unawaited(
      _wakelock.setEnabled(visible && isRunning && settings.keepScreenAwake),
    );

    // The sound plays whenever a focus interval runs, visible or not: the
    // native service stops itself at the end time. Sent before the progress
    // notification so a stop is handled first.
    final playing =
        isRunning &&
        state.sessionType == SessionType.focus &&
        settings.ambientId != noSoundId;
    final ambient = (
      playing ? settings.ambientId : null,
      settings.ambientVolume,
      playing ? state.targetEndEpochMs : null,
      _progressTitle(state),
    );
    if (ambient != _ambientSent) {
      _ambientSent = ambient;
      final (soundId, volume, endsAt, title) = ambient;
      unawaited(
        _ambient.sync(
          soundId: soundId,
          volume: volume,
          endsAtEpochMs: endsAt,
          title: title,
        ),
      );
    }
    _syncProgress(state);
    _syncWidget(state);

    final end = isRunning ? state.targetEndEpochMs : null;
    // With auto-start, the next interval runs on its own: a second alarm
    // tells the user when that one ends.
    final chained = end == null ? null : machine.chainedInterval(state);
    final delay = visible ? alarmGraceMs : 0;
    final alarms = end == null
        ? null
        : (
            end + delay,
            chained == null ? null : chained.endEpochMs + delay,
            settings.chimeId,
            settings.hapticsEnabled,
            settings.roundsBeforeLongBreak,
          );
    if (alarms == _alarmsSet) return;
    _alarmsSet = alarms;
    if (end == null) {
      // Pending alarms only: a completion just shown stays in the shade.
      unawaited(_notifications.cancelAlarms());
      return;
    }
    _exactAlarmEnd = null;
    _scheduleAlarm(
      end + delay,
      _completionMessage(state, settings),
      settings,
      exactEnd: visible ? null : end,
    );
    if (chained == null) {
      unawaited(_notifications.cancelChained());
    } else {
      _scheduleAlarm(
        chained.endEpochMs + delay,
        _completionMessage(chained.next, settings),
        settings,
        chained: true,
      );
    }
  }

  /// The same notification as in the background, so sound and vibration are
  /// identical everywhere. Its channel vibrates even when the system's touch
  /// feedback is off, unlike HapticFeedback. [finished] is the interval that
  /// just ended.
  Future<void> signalCompletion(
    TimerState finished,
    TimerSettings settings,
  ) async {
    // The hidden exact alarm rang.
    if (finished.targetEndEpochMs == _exactAlarmEnd) return;
    final (title, body) = _completionMessage(finished, settings);
    final shown = await _notifications.showCompletion(
      title: title,
      body: body,
      chimeId: settings.chimeId,
      vibrate: settings.hapticsEnabled,
    );
    if (!shown) await _audio.playChime(settings.chimeId);
  }

  void _scheduleAlarm(
    int atMs,
    (String, String) message,
    TimerSettings settings, {
    bool chained = false,
    int? exactEnd,
  }) {
    final (title, body) = message;
    final alarms = _alarmsSet;
    final at = DateTime.fromMillisecondsSinceEpoch(atMs);
    unawaited(
      _notifications
          .scheduleCompletion(
            atEpochMs: atMs,
            title: title,
            body: body,
            chimeId: settings.chimeId,
            vibrate: settings.hapticsEnabled,
            chained: chained,
          )
          .then(
            (exact) {
              debugPrint('Pomodoro: alarm set for $at (exact: $exact)');
              if (exact && exactEnd != null && alarms == _alarmsSet) {
                _exactAlarmEnd = exactEnd;
              }
            },
            onError: (Object error) {
              debugPrint('Pomodoro: alarm for $at not set: $error');
              if (alarms == _alarmsSet) _alarmsSet = null; // retried next sync
            },
          ),
    );
  }

  /// Keeps the ongoing notification in step with a running or paused
  /// interval and removes it otherwise.
  void _syncProgress(TimerState state) {
    final progress = switch (state.status) {
      TimerStatus.running => (
        _progressTitle(state),
        state.targetEndEpochMs,
        null,
      ),
      TimerStatus.paused => (
        _progressTitle(state),
        null,
        state.remainingMsWhenPaused,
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

  /// Keeps the home screen widget in step with the state. The widget ticks
  /// by itself from the end time, so this only sends changes.
  void _syncWidget(TimerState state) {
    final running = state.status == TimerStatus.running;
    final shown = (
      state.status.name,
      _progressTitle(state),
      running ? state.targetEndEpochMs : null,
      running ? null : state.remainingMsWhenPaused,
      state.sessionType != SessionType.focus,
    );
    if (shown == _widgetSent) return;
    _widgetSent = shown;
    final (status, title, endsAt, remaining, isBreak) = shown;
    unawaited(
      _widget.update(
        status: status,
        title: title,
        endsAtEpochMs: endsAt,
        remainingMs: remaining,
        isBreak: isBreak,
      ),
    );
  }

  static String _progressTitle(TimerState state) =>
      '${state.sessionType.label} · '
      'Round ${state.currentRound} of ${state.totalRounds}';

  static (String, String) _completionMessage(
    TimerState running,
    TimerSettings settings,
  ) {
    if (running.sessionType != SessionType.focus) {
      return ('Break over', 'Ready for the next focus session.');
    }
    // Same rule as the state machine, so the text matches the next interval
    // even if rounds were changed while this one ran.
    final next = running.currentRound >= settings.roundsBeforeLongBreak
        ? 'long'
        : 'short';
    return ('Focus session complete', 'Time for a $next break.');
  }
}

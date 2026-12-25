import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/core/domain/timer_models.dart';
import 'package:pomodoro/features/timer/data/tag_repository.dart';
import 'package:pomodoro/features/timer/data/timer_snapshot_repository.dart';
import 'package:pomodoro/features/timer/domain/pomodoro_state_machine.dart';
import 'package:pomodoro/features/timer/presentation/timer_controller.dart';
import 'package:pomodoro/features/timer/presentation/timer_effects.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../../helpers/fake_platform.dart';
import '../../../helpers/test_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database database;
  late DateTime now;
  late TimerController controller;
  late List<String> announced;
  late FakeNotificationService notifications;
  late FakeAudioService audio;
  late FakeAmbientService ambient;
  late FakeWakelockService wakelock;
  late FakeTimerWidgetService widget;
  late FakeAnalyticsService analytics;

  TimerController buildController() => TimerController(
    snapshotRepository: TimerSnapshotRepository(database),
    tagRepository: TagRepository(database),
    notifications: notifications,
    audio: audio,
    ambient: ambient,
    wakelock: wakelock,
    widget: widget,
    analytics: analytics,
    clock: () => now,
  );

  void setLifecycle(AppLifecycleState state) =>
      WidgetsBinding.instance.handleAppLifecycleStateChanged(state);

  setUp(() async {
    database = await openTestDatabase();
    now = DateTime(2026, 12, 13, 9);
    notifications = FakeNotificationService();
    audio = FakeAudioService();
    ambient = FakeAmbientService();
    wakelock = FakeWakelockService();
    widget = FakeTimerWidgetService();
    analytics = FakeAnalyticsService();
    setLifecycle(AppLifecycleState.resumed);
    controller = buildController();
    announced = [];
    controller.announcements.listen(announced.add);
  });

  tearDown(() async {
    controller.dispose();
    await database.close();
  });

  Future<TimerState?> savedSnapshot() =>
      TimerSnapshotRepository(database).load();

  test(
    'first launch starts idle on the first preset tag and persists',
    () async {
      await controller.init();
      expect(controller.state.status, TimerStatus.idle);
      expect(controller.activeTag?.name, 'Deep Work');
      expect(controller.displayRemainingMs, 25 * 60 * 1000);
      expect((await savedSnapshot())?.status, TimerStatus.idle);
    },
  );

  test('usage events carry the interval and never the tag', () async {
    await controller.init();
    await controller.startOrResume();
    now = now.add(const Duration(minutes: 10));
    await controller.pause();
    await controller.startOrResume();
    final tag = await controller.createTag(name: 'Secret', colorHex: 1);
    await controller.updateTag(tag.id, name: 'Secret Project', colorHex: 1);
    now = now.add(const Duration(minutes: 26));
    await controller.handleAction('tick');
    String focus(int elapsed) =>
        '{type: focus, planned_minutes: 25, elapsed_minutes: $elapsed, has_tag: true}';
    expect(analytics.events, [
      'timer_start ${focus(0)}',
      'timer_pause ${focus(10)}',
      'timer_resume ${focus(10)}',
      'tag_created',
      'tag_updated',
      'session_complete ${focus(25)}',
    ]);
  });

  test('start, pause and resume persist and announce transitions', () async {
    await controller.init();

    await controller.startOrResume();
    expect(
      (await savedSnapshot())?.targetEndEpochMs,
      now.millisecondsSinceEpoch + 25 * 60 * 1000,
    );

    now = now.add(const Duration(minutes: 10));
    expect(controller.displayRemainingMs, 15 * 60 * 1000);

    await controller.pause();
    expect((await savedSnapshot())?.remainingMsWhenPaused, 15 * 60 * 1000);

    await controller.startOrResume();
    await Future<void>.delayed(Duration.zero);
    expect(announced, [
      'Focus timer started',
      'Focus timer paused',
      'Focus timer resumed',
    ]);
  });

  test('cold start records an interval that finished while closed', () async {
    var recorded = 0;
    controller.sessionRecorded.listen((_) => recorded++);
    final end = now.subtract(const Duration(hours: 1));
    await TimerSnapshotRepository(database).save(
      TimerState(
        status: TimerStatus.running,
        sessionType: SessionType.focus,
        activeTagId: 'coding',
        currentRound: 1,
        totalRounds: 4,
        plannedDurationMs: 25 * 60 * 1000,
        remainingMsWhenPaused: 25 * 60 * 1000,
        targetEndEpochMs: end.millisecondsSinceEpoch,
      ),
    );

    await controller.init();

    expect(controller.state.status, TimerStatus.completed);
    expect(controller.state.sessionType, SessionType.shortBreak);
    // Completed shows the prepared break, ready to start.
    expect(controller.displayRemainingMs, 5 * 60 * 1000);
    expect(controller.displayProgress, 0);

    final sessions = await database.query('focus_sessions');
    expect(sessions.single['tag_id'], 'coding');
    expect(sessions.single['completed_at_ms'], end.millisecondsSinceEpoch);
    expect((await savedSnapshot())?.status, TimerStatus.completed);

    await Future<void>.delayed(Duration.zero);
    expect(recorded, 1);
  });

  test('reopening after completion does not record it twice', () async {
    await controller.init();
    await controller.startOrResume();
    now = now.add(const Duration(minutes: 30));

    final reopened = buildController();
    await reopened.init();
    final again = buildController();
    await again.init();
    reopened.dispose();
    again.dispose();

    expect(await database.query('focus_sessions'), hasLength(1));
  });

  test('creating a tag adds it without selecting it', () async {
    await controller.init();
    final tag = await controller.createTag(
      name: 'Writing',
      colorHex: 0xFFFBBF24,
    );
    expect(controller.tags.last.id, tag.id);
    expect(controller.activeTag?.name, 'Deep Work');
    await controller.selectTag(tag.id);
    expect((await savedSnapshot())?.activeTagId, tag.id);
  });

  test('the focus sound is asked for again when the app is shown', () async {
    await controller.init();
    await controller.updateSettings(
      controller.settings.copyWith(ambientId: 'rain'),
    );
    await controller.startOrResume();
    expect(ambient.last?.$1, 'rain');

    // The native service stops by itself when another app takes audio, so nothing changes in Dart; returning to the app must send the call again.
    setLifecycle(AppLifecycleState.inactive);
    setLifecycle(AppLifecycleState.hidden);
    final before = ambient.syncs.length;
    setLifecycle(AppLifecycleState.inactive);
    setLifecycle(AppLifecycleState.resumed);
    expect(ambient.syncs.length, before + 1);
    expect(ambient.last?.$1, 'rain');
  });

  test('the tag is locked while the timer runs', () async {
    await controller.init();
    await controller.startOrResume();
    expect(controller.isTagLocked, isTrue);
    await controller.selectTag('coding');
    expect(controller.activeTag?.id, 'deep-work');

    await controller.pause();
    expect(controller.isTagLocked, isFalse);
    await controller.selectTag('coding');
    expect(controller.activeTag?.id, 'coding');
  });

  test('only a paused, started focus asks before a tag change', () async {
    await controller.init();
    expect(controller.tagChangeSavesSession('coding'), isFalse);

    await controller.startOrResume();
    now = now.add(const Duration(minutes: 10));
    await controller.pause();
    expect(controller.tagChangeSavesSession('coding'), isTrue);
    expect(controller.tagChangeSavesSession('deep-work'), isFalse);

    await controller.reset();
    expect(controller.tagChangeSavesSession('coding'), isFalse);
  });

  test('a tag change can save the time so far and start a new timer', () async {
    await controller.init();
    await controller.startOrResume();
    now = now.add(const Duration(minutes: 10));
    await controller.pause();

    await controller.selectTagAndSplit('coding');

    expect(controller.state.status, TimerStatus.idle);
    expect(controller.activeTag?.id, 'coding');
    expect(controller.state.currentRound, 1);
    expect(controller.displayRemainingMs, 25 * 60 * 1000);
    final saved = (await database.query('focus_sessions')).single;
    expect(saved['tag_id'], 'deep-work');
    expect(saved['outcome'], 'completed');
    expect(saved['actual_duration_sec'], 10 * 60);
    expect(saved['planned_duration_sec'], 10 * 60);
    expect(notifications.progressTitle, isNull);

    await controller.startOrResume();
    now = now.add(const Duration(minutes: 25));
    controller.dispose();
    controller = buildController();
    await controller.init();
    final rows = await database.query(
      'focus_sessions',
      orderBy: 'completed_at_ms',
    );
    expect(rows.map((row) => (row['tag_id'], row['actual_duration_sec'])), [
      ('deep-work', 600),
      ('coding', 1500),
    ]);
    // Both parts belong to the same cycle and round.
    expect(rows.map((row) => row['round_number']).toSet(), {1});
    expect(rows.map((row) => row['cycle_start_ms']).toSet(), hasLength(1));
  });

  test(
    'a setting that does not change lengths leaves the snapshot alone',
    () async {
      await controller.init();
      await database.update('timer_snapshot', {'current_round': 3});
      await controller.updateSettings(
        controller.settings.copyWith(hapticsEnabled: false),
      );
      expect((await savedSnapshot())?.currentRound, 3);

      await controller.updateSettings(
        controller.settings.copyWith(
          focusDuration: const Duration(minutes: 30),
        ),
      );
      expect((await savedSnapshot())?.plannedDurationMs, 30 * 60 * 1000);
    },
  );

  test('a snapshot with a deleted tag falls back to the first tag', () async {
    await TimerSnapshotRepository(database).save(
      TimerState.initial(settings: const TimerSettings(), defaultTagId: 'gone'),
    );
    await controller.init();
    expect(controller.activeTag?.id, 'deep-work');
  });

  test('renaming a tag updates the list and the active tag', () async {
    await controller.init();
    final tag = await controller.updateTag(
      'deep-work',
      name: 'Focus work',
      colorHex: 0xFF38BDF8,
    );
    expect(tag.name, 'Focus work');
    expect(controller.activeTag?.name, 'Focus work');
    await expectLater(
      controller.updateTag('coding', name: 'focus WORK', colorHex: 1),
      throwsA(isA<DuplicateTagNameException>()),
    );
  });

  test('deleting the active tag selects the first remaining tag', () async {
    await controller.init();
    await controller.selectTag('study');
    await controller.deleteTag('reading');
    expect(controller.activeTag?.id, 'study');

    await controller.deleteTag('study');
    expect(controller.activeTag?.id, 'deep-work');
    expect((await savedSnapshot())?.activeTagId, 'deep-work');
    expect(controller.tags.map((tag) => tag.id), ['deep-work', 'coding']);
  });

  test('deleting the last tag leaves no active tag', () async {
    await controller.init();
    for (final id in ['deep-work', 'coding', 'study', 'reading']) {
      await controller.deleteTag(id);
    }
    expect(controller.tags, isEmpty);
    expect(controller.activeTag, isNull);
    expect((await savedSnapshot())?.activeTagId, isNull);
  });

  test('an alarm that could not be set is set at the next change', () async {
    notifications.scheduleFails = true;
    await controller.init();
    await controller.startOrResume();
    await pumpEventQueue();
    expect(notifications.scheduledAtMs, isNull);

    notifications.scheduleFails = false;
    await controller.updateSettings(controller.settings);
    expect(notifications.scheduledAtMs, isNotNull);
  });

  test('skip announces the next interval', () async {
    await controller.init();
    await controller.skip();
    await Future<void>.delayed(Duration.zero);
    expect(controller.state.sessionType, SessionType.shortBreak);
    expect(announced, ['Skipped. Short break timer ready']);
  });

  test(
    'first start asks for notification permission and holds wakelock',
    () async {
      await controller.init();
      expect(notifications.permissionRequests, 0);
      await controller.startOrResume();
      expect(notifications.permissionRequests, 1);
      expect(wakelock.enabled, isTrue);
      await controller.pause();
      expect(wakelock.enabled, isFalse);
    },
  );

  group('focus sound', () {
    const rain = TimerSettings(ambientId: 'rain', ambientVolume: 70);

    test('plays only while a focus interval runs', () async {
      await controller.init();
      await controller.updateSettings(rain);
      expect(ambient.last, (null, 70, null));

      await controller.startOrResume();
      final end = now.millisecondsSinceEpoch + 25 * 60 * 1000;
      expect(ambient.last, ('rain', 70, end));

      await controller.pause();
      expect(ambient.last?.$1, isNull);
      await controller.startOrResume();
      expect(ambient.last?.$1, 'rain');

      // The service keeps playing when the app is hidden.
      setLifecycle(AppLifecycleState.inactive);
      setLifecycle(AppLifecycleState.hidden);
      expect(ambient.last?.$1, 'rain');
      setLifecycle(AppLifecycleState.inactive);
      setLifecycle(AppLifecycleState.resumed);

      await controller.skip();
      expect(ambient.last?.$1, isNull);
      await controller.startOrResume();
      expect(controller.state.sessionType, SessionType.shortBreak);
      expect(ambient.last?.$1, isNull);
    });

    test('passes a volume change to the running sound', () async {
      await controller.init();
      await controller.updateSettings(rain);
      await controller.startOrResume();
      await controller.updateSettings(rain.copyWith(ambientVolume: 30));
      expect(ambient.last?.$1, 'rain');
      expect(ambient.last?.$2, 30);
    });

    test('None never plays', () async {
      await controller.init();
      await controller.startOrResume();
      expect(ambient.syncs.map((sync) => sync.$1), everyElement(isNull));
    });
  });

  test(
    'sets the alarm on start and moves it to the exact end while hidden',
    () async {
      await controller.init();
      await controller.startOrResume();
      final end = now.millisecondsSinceEpoch + 25 * 60 * 1000;
      expect(notifications.scheduledAtMs, end + TimerEffects.alarmGraceMs);

      setLifecycle(AppLifecycleState.inactive);
      setLifecycle(AppLifecycleState.hidden);
      expect(notifications.scheduledAtMs, end);
      expect(notifications.scheduledTitle, 'Focus session complete');
      expect(wakelock.enabled, isFalse);

      setLifecycle(AppLifecycleState.inactive);
      setLifecycle(AppLifecycleState.resumed);
      expect(notifications.scheduledAtMs, end + TimerEffects.alarmGraceMs);
      expect(wakelock.enabled, isTrue);
    },
  );

  test('a controller built while hidden sets the exact alarm', () async {
    setLifecycle(AppLifecycleState.inactive);
    setLifecycle(AppLifecycleState.hidden);
    await controller.init();
    await controller.startOrResume();
    expect(
      notifications.scheduledAtMs,
      now.millisecondsSinceEpoch + 25 * 60 * 1000,
    );
  });

  test('the widget gets each state', () async {
    await controller.init();
    final start = now.millisecondsSinceEpoch;
    expect(widget.last, ('idle', null, 25 * 60 * 1000));

    await controller.startOrResume();
    expect(widget.last, ('running', start + 25 * 60 * 1000, null));

    now = now.add(const Duration(minutes: 10));
    await controller.pause();
    expect(widget.last, ('paused', null, 15 * 60 * 1000));
  });

  group('actions from the widget or notification', () {
    test('pause and resume apply once, and only in a fitting state', () async {
      await controller.init();
      await controller.handleAction('pause');
      expect(controller.state.status, TimerStatus.idle);

      await controller.startOrResume();
      now = now.add(const Duration(minutes: 10));
      await controller.handleAction('resume');
      expect(controller.state.status, TimerStatus.running);

      await controller.handleAction('pause');
      await controller.handleAction('pause');
      expect(controller.state.status, TimerStatus.paused);
      expect(controller.state.remainingMsWhenPaused, 15 * 60 * 1000);
      expect((await savedSnapshot())?.status, TimerStatus.paused);

      await controller.handleAction('resume');
      expect(
        controller.state.targetEndEpochMs,
        now.millisecondsSinceEpoch + 15 * 60 * 1000,
      );
    });

    test('the tap time counts, not the time the run took to start', () async {
      await controller.init();
      await controller.startOrResume();
      final start = now.millisecondsSinceEpoch;

      // The tap was at 10 minutes; the run with no screen began 2 s later.
      now = now.add(const Duration(minutes: 10, seconds: 2));
      await controller.handleAction('pause', atMs: start + 10 * 60 * 1000);
      expect(controller.state.remainingMsWhenPaused, 15 * 60 * 1000);

      now = now.add(const Duration(minutes: 5));
      final tap = now.millisecondsSinceEpoch - 1000;
      await controller.handleAction('resume', atMs: tap);
      expect(controller.state.targetEndEpochMs, tap + 15 * 60 * 1000);
    });

    test('start needs the permission prompt first', () async {
      notifications.permissionAsked = false;
      await controller.init();
      expect(await controller.handleAction('start'), isFalse);
      expect(controller.state.status, TimerStatus.idle);

      notifications.permissionAsked = true;
      expect(await controller.handleAction('start'), isTrue);
      expect(controller.state.status, TimerStatus.running);
    });

    test('a run with no screen shows only the result of the action', () async {
      await controller.init();
      await controller.startOrResume();
      controller.dispose();
      final updates = widget.updates.length;
      final posts = notifications.progressPosts;

      controller = buildController();
      await controller.init(headless: true);
      expect(widget.updates.length, updates);
      expect(notifications.progressPosts, posts);

      await controller.handleAction('pause');
      expect(widget.updates.skip(updates).map((update) => update.$1), [
        'paused',
      ]);
    });

    test('a run with no screen keeps alarms exact and stays silent', () async {
      await controller.init();
      await controller.startOrResume();
      final end = now.millisecondsSinceEpoch + 25 * 60 * 1000;
      controller.dispose();

      now = now.add(const Duration(minutes: 26));
      controller = buildController();
      await controller.init(headless: true);
      await controller.handleAction('tick');
      expect(controller.state.status, TimerStatus.completed);
      expect(notifications.shown, isEmpty);
      expect(
        (await database.query('focus_sessions')).single['completed_at_ms'],
        end,
      );

      await controller.handleAction('start');
      expect(
        notifications.scheduledAtMs,
        now.millisecondsSinceEpoch + 5 * 60 * 1000,
      );
    });
  });

  test('a chime change while running sets the alarm again', () async {
    await controller.init();
    await controller.startOrResume();
    await controller.updateSettings(
      controller.settings.copyWith(chimeId: 'woodblock'),
    );
    expect(notifications.scheduledChimeId, 'woodblock');
  });

  test('auto-start schedules a second alarm for the next interval', () async {
    controller.dispose();
    controller = TimerController(
      snapshotRepository: TimerSnapshotRepository(database),
      tagRepository: TagRepository(database),
      notifications: notifications,
      audio: audio,
      ambient: ambient,
      wakelock: wakelock,
      widget: widget,
      analytics: analytics,
      settings: const TimerSettings(autoStartBreaks: true),
      clock: () => now,
    );
    await controller.init();
    await controller.startOrResume();

    setLifecycle(AppLifecycleState.inactive);
    setLifecycle(AppLifecycleState.hidden);
    final start = now.millisecondsSinceEpoch;
    expect(notifications.scheduledAtMs, start + 25 * 60 * 1000);
    expect(notifications.chainedAtMs, start + 30 * 60 * 1000);
    expect(notifications.chainedTitle, 'Break over');

    setLifecycle(AppLifecycleState.inactive);
    setLifecycle(AppLifecycleState.resumed);
    expect(
      notifications.chainedAtMs,
      start + 30 * 60 * 1000 + TimerEffects.alarmGraceMs,
    );
  });

  test('after a long lock, catch-up finishes the announced interval', () async {
    controller.dispose();
    controller = TimerController(
      snapshotRepository: TimerSnapshotRepository(database),
      tagRepository: TagRepository(database),
      notifications: notifications,
      audio: audio,
      ambient: ambient,
      wakelock: wakelock,
      widget: widget,
      analytics: analytics,
      settings: const TimerSettings(autoStartBreaks: true),
      clock: () => now,
    );
    await controller.init();
    await controller.startOrResume();
    setLifecycle(AppLifecycleState.inactive);
    setLifecycle(AppLifecycleState.hidden);

    now = now.add(const Duration(minutes: 31));
    setLifecycle(AppLifecycleState.inactive);
    setLifecycle(AppLifecycleState.resumed);
    await Future<void>.delayed(Duration.zero);

    expect(controller.state.status, TimerStatus.completed);
    expect(controller.state.sessionType, SessionType.focus);
    expect(controller.state.currentRound, 2);
    final rows = await database.query(
      'focus_sessions',
      orderBy: 'completed_at_ms',
    );
    expect(rows.map((row) => row['session_type']), ['focus', 'shortBreak']);
  });

  test(
    'a completion seen in the app rings once and keeps it in the shade',
    () async {
      await controller.init();
      await controller.startOrResume();
      final cancels = notifications.completionCancels;

      now = now.add(const Duration(minutes: 25, milliseconds: 100));
      await Future<void>.delayed(const Duration(milliseconds: 250));
      expect(notifications.shown, ['Focus session complete']);
      expect(notifications.scheduledAtMs, isNull);
      expect(notifications.completionCancels, cancels);
    },
  );

  for (final exact in [true, false]) {
    test(
      'a completion the hidden alarm rang is signalled again only if the alarm was not exact (exact: $exact)',
      () async {
        notifications.exactAlarms = exact;
        await controller.init();
        await controller.startOrResume();
        final end = now.millisecondsSinceEpoch + 25 * 60 * 1000;
        setLifecycle(AppLifecycleState.inactive);
        setLifecycle(AppLifecycleState.hidden);
        await Future<void>.delayed(Duration.zero);

        now = DateTime.fromMillisecondsSinceEpoch(end + 1000);
        setLifecycle(AppLifecycleState.inactive);
        setLifecycle(AppLifecycleState.resumed);
        await Future<void>.delayed(Duration.zero);
        expect(
          notifications.shown,
          exact ? isEmpty : ['Focus session complete'],
        );
      },
    );
  }

  test('skip and reset record the time run without counting it', () async {
    await controller.init();
    await controller.startOrResume();
    now = now.add(const Duration(minutes: 3));
    expect(controller.startedFocusTime, const Duration(minutes: 3));
    await controller.skip();
    expect(controller.startedFocusTime, isNull);

    await controller.startOrResume();
    now = now.add(const Duration(minutes: 1));
    await controller.reset();

    final rows = await database.query(
      'focus_sessions',
      orderBy: 'completed_at_ms',
    );
    expect(rows.map((row) => (row['outcome'], row['actual_duration_sec'])), [
      ('skipped', 180),
      ('stopped', 60),
    ]);
    expect(
      rows.first['started_at_ms'],
      DateTime(2026, 12, 13, 9).millisecondsSinceEpoch,
    );
  });

  test('ongoing notification follows running, paused and idle', () async {
    await controller.init();
    expect(notifications.progressTitle, isNull);

    await controller.startOrResume();
    expect(notifications.progressTitle, 'Focus · Round 1 of 4');
    expect(notifications.progressRemainingMs, isNull);
    expect(
      notifications.progressEndsAtMs,
      now.millisecondsSinceEpoch + 25 * 60 * 1000,
    );

    now = now.add(const Duration(minutes: 5, seconds: 30));
    await controller.pause();
    expect(notifications.progressRemainingMs, (19 * 60 + 30) * 1000);
    expect(notifications.progressEndsAtMs, isNull);

    await controller.reset();
    expect(notifications.progressTitle, isNull);
  });

  test('ongoing notification is not reposted on visibility changes', () async {
    await controller.init();
    await controller.startOrResume();
    final posts = notifications.progressPosts;

    setLifecycle(AppLifecycleState.inactive);
    setLifecycle(AppLifecycleState.hidden);
    setLifecycle(AppLifecycleState.inactive);
    setLifecycle(AppLifecycleState.resumed);
    expect(notifications.progressPosts, posts);
  });

  test('notifies a live completion but not a stale one', () async {
    await controller.init();
    await controller.startOrResume();

    now = now.add(const Duration(minutes: 25, milliseconds: 100));
    await Future<void>.delayed(const Duration(milliseconds: 250));
    expect(controller.state.status, TimerStatus.completed);
    expect(notifications.shown, ['Focus session complete']);
    expect(audio.played, isEmpty);

    await controller.startOrResume();
    setLifecycle(AppLifecycleState.inactive);
    setLifecycle(AppLifecycleState.hidden);
    now = now.add(const Duration(hours: 1));
    setLifecycle(AppLifecycleState.inactive);
    setLifecycle(AppLifecycleState.resumed);
    await Future<void>.delayed(Duration.zero);
    expect(controller.state.sessionType, SessionType.focus);
    expect(notifications.shown, ['Focus session complete']);
  });

  test(
    'falls back to the in-app chime when notifications are blocked',
    () async {
      notifications.notificationsEnabled = false;
      await controller.init();
      await controller.startOrResume();

      now = now.add(const Duration(minutes: 25, milliseconds: 100));
      await Future<void>.delayed(const Duration(milliseconds: 250));
      expect(audio.played, ['soft_bell']);
    },
  );

  test('settings apply now when idle, next interval when running', () async {
    await controller.init();
    await controller.updateSettings(
      const TimerSettings(focusDuration: Duration(minutes: 50)),
    );
    expect(controller.displayRemainingMs, 50 * 60 * 1000);
    expect((await savedSnapshot())?.plannedDurationMs, 50 * 60 * 1000);

    await controller.startOrResume();
    await controller.updateSettings(
      const TimerSettings(
        focusDuration: Duration(minutes: 50),
        shortBreakDuration: Duration(minutes: 10),
        keepScreenAwake: false,
      ),
    );
    expect(controller.state.plannedDurationMs, 50 * 60 * 1000);
    expect(wakelock.enabled, isFalse);

    await controller.skip();
    expect(controller.displayRemainingMs, 10 * 60 * 1000);
  });

  test('fewer rounds clamp the current round when idle', () async {
    await controller.init();
    await controller.skip(); // short break 1
    await controller.skip(); // focus 2
    await controller.skip(); // short break 2
    await controller.skip(); // focus 3
    await controller.updateSettings(
      const TimerSettings(roundsBeforeLongBreak: 2),
    );
    expect(controller.state.currentRound, 2);
    expect(controller.state.totalRounds, 2);
  });
}

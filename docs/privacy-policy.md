# Privacy Policy — Pomodoro

_Effective date: 25 December 2026_

Pomodoro ("the app") is a focus timer that works fully offline. This policy
explains what the app does with your information.

## Summary

- No account, no ads, no personal data collected.
- Your sessions, tags and settings stay on your device.
- The app asks you once, when you first open it, if you want to share
  anonymous usage data and crash reports with PostHog. Nothing is
  sent unless you say yes. It asks again if another company is to receive
  the data. You can change your answer at any time in
  **Settings > Share Anonymous Usage Data**.

## Data stored on your device

The app stores the following locally on your device only:

- Completed focus sessions (start and end time, duration, and the tag you chose)
- The tags you create
- The current timer state, so a running timer survives the app being closed
- Your settings (durations, goal, auto-start, chime, focus sound, haptics, keep-screen-awake, theme, usage data sharing)

This data never leaves your device. It is removed when you uninstall the app
or clear its storage in Android settings. You can delete individual sessions
from the Stats screen.

## Anonymous usage data and crash reports

The app uses **PostHog**, with data stored in the European Union, to
learn which features are used and to fix crashes. Sharing is off until you
say yes when the app first asks. To change your answer, open **Settings >
Share Anonymous Usage Data**.

What is sent:

- **Usage events.** Fixed event names with fixed values, such as: the app
  was installed, updated, opened or left; the timer
  was started, paused, reset or skipped; a focus session or break finished
  (only its type); a tab was opened (Timer, Stats or Settings); a setting was
  changed (the setting name and its new value, such as "focus minutes: 30");
  a tag was created, changed or deleted (no name); a session was saved by
  switching tags, or deleted from history (no details of the session); the
  button to allow on-time alerts was tapped.
- **Crash reports.** The error, the app's code trace, and device details at
  the time of the crash, such as device model, Android version and app
  version.
- **Technical details PostHog adds on its own.** Random identifiers made by
  PostHog (not linked to you, and not your Android ID or advertising ID), app
  version, Android version, device model, screen size, language, time zone,
  connection type, mobile network name, and the time of use. PostHog also
  receives your phone's IP address when the data is sent, as with any
  internet request. The app tells PostHog not to work out a location from it.

What is never sent:

- Your name, email, phone number, or any account detail
- Tag names, or anything you type in the app
- Your session history, goals, or stats
- Your precise location, contacts, photos, or files
- The Android advertising ID or the Android ID. The app does not use them.

PostHog processes this data for us. See the
[PostHog privacy policy](https://posthog.com/privacy). We use it
only to improve the app. It is not used for ads and not sold.

If you say no, nothing is collected. If you turn sharing off later, the app
sends what it had already collected and then stops. If you turn it on again,
new data gets a new random identifier. Data already sent stays with PostHog
for a limited period, and cannot be linked back to you.

## Permissions

- **Internet and network state** — only to send the anonymous usage data and
  crash reports above. All timer features work without a connection.
- **Notifications** — to show the current round and time left while the
  timer runs or is paused, and to tell you when a focus session or break
  ends.
- **Alarms & reminders (exact alarms)** — so that notification arrives on
  time, even when the phone is idle.
- **Vibration** — to vibrate when a session ends, if you enable Haptic
  Feedback.
- **Foreground service (media playback)** — to keep the background sound
  you choose playing during a focus session while the screen is off. It
  runs only during a focus session and stops when the session ends.
- **Prevent the phone from sleeping (wake lock)** — to keep that sound
  playing without interruption while the screen is off.

## Children

The app is not directed at children and collects no personal information
from anyone.

## Changes

If this policy changes, the updated version will be published at this same
address with a new effective date.

## Contact

Questions about this policy: [dev@harrsh.com](mailto:dev@harrsh.com)

# Product decisions

- Colour scheme (black and white) is final. Do not change colours.
- Roadmap lives in docs/ui-ux-feature-plan.md (proposal; owner decisions are at its top).
- Ambient focus sound must keep playing with the screen off (foreground service).
- Focus time that ran counts toward Today, heatmap, streak, chart and tags, whether the interval finished, was stopped or was skipped (owner: the user worked it). Intervals that never ran count nowhere. The user can delete any row from the lists.
- Data policy (owner): the app is new, few users. A new database version drops every saved row and starts fresh. No migrations, no support for old rows.
- The tag cannot change while the timer runs (pill disabled). Paused with time run: one question ("Your 3m session will be saved with Coding. A new session is ready with Study.", Cancel or Switch). Switch saves the time so far with the old tag (as completed, counted) and leaves a new full-length focus ready with the new tag, same round. No "whole session" option. Deleting the active tag switches to the first remaining tag.
- Android Auto Backup is off (allowBackup=false). Privacy policy text stays as is.
- Auto-start catches up while the phone is locked (next interval starts when the previous ends). On open, the interval the second alarm announced is also finished and recorded (an auto-started focus then counts in stats); only one extra interval, later ones wait for the user (owner choice).
- Daily goal is a minutes stepper (15m to 8h, default focus length x rounds until changed).
- Ambient sounds are Rain, Stream, Forest (birds) and Wind, from owner-supplied recordings (owner confirmed CC0 or own). None are generated. Total 2 MB or less. Wind replaced Brown Noise.
- Ambient sound is a native Kotlin foreground service (no new package). Approved: WAKE_LOCK permission; sound starts only while the app is visible, so a focus auto-started while the phone is locked is silent. Files: mono Opus in Ogg, res/raw/ambient_<id>.ogg.
- Another app takes audio (e.g. YouTube Music): the sound stops. Returning to the app restarts it only if no other audio is playing (owner choice).
- Each Reset interval or Start over opens a new cycle in History. A mode change keeps the cycle (owner).
- Play listing screenshots (`fastlane/.../phoneScreenshots/`) are 8 dark-theme images, numbered in show order (Play allows at most 8). Replace them on a UI release.
- App icon (owner): white focus arc on a dark ring, white centre dot, small blue knob at the arc head. Sources are media/icon.svg, media/icon_foreground.svg and media/icon.png. Launcher foreground is the hand-written vector drawable res/drawable/ic_launcher_foreground.xml. Legacy mipmaps and the Play icon are PNGs rendered straight from the SVG at each size. flutter_launcher_icons is removed.
- History cycle card is lean (owner): rounds done, focus time on the right, one line with time range and breaks. No Paused, Waiting, Planned or settings note.

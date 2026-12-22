# Product decisions

- Colour scheme (black and white) is final. Do not change colours.
- Roadmap lives in docs/ui-ux-feature-plan.md (proposal; owner decisions are at its top).
- Ambient focus sound must keep playing with the screen off (foreground service).
- Skipped and stopped focus minutes do not count toward Today, heatmap or streak. They are stored and shown only in cycle details.
- Android Auto Backup is off (allowBackup=false). Privacy policy text stays as is.
- Auto-start catches up while the phone is locked (next interval starts when the previous ends).
- Daily goal is a minutes stepper (15m to 8h, default focus length x rounds until changed).
- Ambient sounds are Rain, Stream, Forest (birds) and Wind, from owner-supplied recordings (owner confirmed CC0 or own). None are generated. Total 2 MB or less. Wind replaced Brown Noise.
- Ambient sound is a native Kotlin foreground service (no new package). Approved: WAKE_LOCK permission; sound starts only while the app is visible, so a focus auto-started while the phone is locked is silent. Files: mono Opus in Ogg, res/raw/ambient_<id>.ogg.

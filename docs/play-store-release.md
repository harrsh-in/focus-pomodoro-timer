# Google Play Release Guide

How to sign, build and publish `com.harrsh.pomodoroapp` to Google Play.

## 1. One-time: create the upload key

Google Play App Signing holds the real app-signing key. You sign uploads with
your own **upload key**. Keep it outside the repository.

```sh
mkdir -p ~/keys
keytool -genkeypair -v \
  -keystore ~/keys/pomodoro-upload.jks \
  -storetype JKS -keyalg RSA -keysize 2048 -validity 10000 \
  -alias upload
```

`keytool` prompts for a password and your name/organization. Then create
`android/key.properties` (gitignored, never commit it):

```properties
storePassword=<the keystore password>
keyPassword=<the key password; same as above unless you chose otherwise>
keyAlias=upload
storeFile=/Users/<you>/keys/pomodoro-upload.jks
```

Use an absolute `storeFile` path. Back up both the `.jks` file and the
passwords (password manager plus an offline copy). If the upload key is lost,
you can request a reset in Play Console (**Test and release > App integrity**),
but that takes days.

Without `android/key.properties`, release builds fall back to the debug key and
print a warning. Play rejects debug-signed bundles.

## 1b. One-time per machine: PostHog token

Usage events and crash reports go to PostHog project 417671 on EU servers.
Copy `.env.example` to `.env` (gitignored) and fill in the project token. The
EU address is fixed in the code. A build without the token works, but sends
nothing. Do not publish such a build.

Keep these PostHog settings, as the privacy policy depends on them:

- Settings > Project > IP data capture configuration: **Discard client IP
  data** is on.
- The data processing agreement with PostHog was signed on 25 December 2026.
  Keep the PDF outside the repository.
- Event retention is 12 months. If the plan or the period changes, update the
  privacy policy.

Each release build also uploads its R8 code map to PostHog, so Kotlin crashes
show real names. This needs the [hog CLI](https://posthog.com/docs/cli), logged
in once with `hog auth login`. The map holds code names only, no user data.

Nothing is sent from debug builds, or before the user says yes. To test, run
`bash scripts/dev.sh`, tap **Share** and open **Activity** in PostHog. New
events can take a few minutes to show. Charts that filter out test users hide
these installs, because they do not come from a store.

| Event | Properties |
| :--- | :--- |
| `timer_start`, `timer_pause`, `timer_resume`, `timer_reset`, `timer_skip`, `session_complete` | `type`, `planned_minutes`, `elapsed_minutes`, `has_tag` |
| `session_type_select` | `type` |
| `setting_changed` | `name`, `value` |
| `rounds_reset`, `session_split`, `session_deleted`, `tag_created`, `tag_updated`, `tag_deleted`, `alerts_on_time_requested`, `usage_sharing_enabled` | none |
| `$screen` | `$screen_name`: `timer`, `stats` or `settings` |
| `$exception`, `Application Installed`, `Application Updated`, `Application Opened`, `Application Backgrounded` | set by the SDK |

There is no event for turning sharing off: after a no, nothing may be sent.
Never add tag names, free text or any user id to an event. Update this table
and `docs/privacy-policy.md` if the data sent changes.

## 2. Every release: build the bundle

1. Bump `version` in `pubspec.yaml`. The number after `+` is the Android
   `versionCode` and must increase with every upload, e.g. `1.0.0+1` then
   `1.0.1+2`.
2. Add release notes as
   `fastlane/metadata/android/en-US/changelogs/<versionCode>.txt`.
3. Check and build. `.env` holds the PostHog token (see `.env.example`); a build
   without the flag sends nothing to PostHog:

   ```sh
   flutter analyze
   flutter test
   flutter build appbundle --release --dart-define-from-file=.env
   ```

4. Confirm the bundle is signed with the upload key, not the debug key:

   ```sh
   keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab
   ```

   The owner must be the name you entered in section 1, not `CN=Android Debug`.

Output: `build/app/outputs/bundle/release/app-release.aab`. Native debug
symbols are included in the bundle, so Play Console can symbolicate native
crashes.

### Optional: try the release build on a phone first

```sh
flutter build apk --release --dart-define-from-file=.env
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

If a debug build is installed, the signatures differ and the install fails.
Run `adb uninstall com.harrsh.pomodoroapp` first. **This deletes the app's local
sessions and settings on that phone.**

Release smoke test:

- [ ] Launch shows a dark window, with no white flash.
- [ ] First **Start** asks for notification permission; Allow.
- [ ] Settings: Short Break 1m. Skip to the break, Start, stay in the app: at
      0:00 the notification appears with the selected chime and vibration.
- [ ] Repeat with the app in the background or the screen off: the
      notification arrives on time.
- [ ] Settings > Completion Chime > tap each option: preview plays.
- [ ] Stats shows the completed focus session after a focus round.
- [ ] Settings > Background Sound > Rain: a preview plays. Start a focus,
      lock the screen: the sound keeps playing. It stops at 0:00.
- [ ] During a focus with sound, pause: sound stops. Resume: it plays again.
- [ ] Unplug wired or Bluetooth headphones during a focus: sound stops.
- [ ] Receive a call during a focus: sound pauses and resumes after.

## 3. Play Console: app setup (first release only)

**Create app**: App name `Pomodoro: Focus Timer` (max 30 characters), default
language, type **App**, **Free**. Accept the declarations.

**App content** (Policy and programs > App content). Every item must be
complete before you can publish:

| Section | Answer |
| :--- | :--- |
| Privacy policy | `https://harrsh-in.github.io/focus-pomodoro-timer/privacy-policy`, published by GitHub Pages from `docs/privacy-policy.md` on `master`. |
| App access | All functionality is available without special access. |
| Ads | No, the app does not contain ads. |
| Content rating | Run the questionnaire: category **Utility/Productivity**, answer No to all content questions. Expected: Everyone / PEGI 3. |
| Target audience | 18 and over, as the privacy policy says. Consent from children has extra rules in the EU. |
| Data safety | Data is collected (PostHog). Declare: **Location > Approximate location** (country and city, from the IP address), **App activity > App interactions**, **App info and performance > Crash logs** and **Diagnostics**, **Device or other IDs** (a random install ID). Purpose: **Analytics**. Not shared (PostHog acts as a processor for the app). All optional: the app asks on first launch and sends nothing until the user says yes; it can be changed in Settings. Encrypted in transit: yes. No account, so no deletion request path. |
| Advertising ID | Select **No**. The app has no `AD_ID` permission. |
| Exact alarm permission | Declare it: the app uses `USE_EXACT_ALARM`, which [Google allows](https://support.google.com/googleplay/android-developer/answer/16558241) for an "alarm or timer app". Steps and text to paste: [release-manual-steps.md](release-manual-steps.md). If Google refuses it, go back to `SCHEDULE_EXACT_ALARM` for all Android versions and ask the user for it on the first **Start**. |
| Foreground service | Declare type **Media playback** (`FOREGROUND_SERVICE_MEDIA_PLAYBACK`). Use: plays the user's chosen ambient sound while a focus interval runs, also with the screen off; it stops at the interval's end. It starts only while the app is open, from a visible Start. Add a short screen recording of Settings > Background Sound and a focus run with the screen off if Play asks for a video. |
| Government apps / Financial features / Health | Not applicable / None. |

**Store listing** (Grow users > Store presence > Main store listing). The
listing lives in `fastlane/metadata/android/en-US/`. Edit it there and paste
into Play Console, so the two stay in sync:

- **App icon**: `images/icon.png`
- **Feature graphic**: `images/featureGraphic.jpg`
- **Phone screenshots**: `images/phoneScreenshots/`. At least 2 (up to 8).
  Each side must be 320–3840 px, and the long side at most 2× the short side.
  To replace one, capture from a phone, then crop out the status and
  navigation bars to 1080×2160:

  ```sh
  adb exec-out screencap -p > timer.png
  sips -c 2160 1080 timer.png
  ```

  Current set, in Play's order: `1_timer`, `2_running`, `3_tags`, `4_sound`,
  `5_stats`, `6_insights`, `7_history`, `8_settings`.
- **Category**: Productivity. **Contact email**: your support address.
- **Short description** (max 80 characters): `short_description.txt`
- **Full description** (max 4000 characters): `full_description.txt`

## 4. Testing track

- **Personal developer accounts created after 13 Nov 2023** need a **closed
  test with at least 12 testers opted in for 14 continuous days** before
  production access is granted. Skip this if Play Console already shows
  production access for this account.
- Either way, upload to **Internal testing** first (Test and release >
  Testing > Internal testing > Create new release). Add testers by email,
  install from the opt-in link, and run the smoke test in section 2 on the
  Play-installed build. That build is signed by Google's app-signing key.

## 5. Production release

1. Test and release > Production > **Create new release**.
2. Upload `app-release.aab`. Release name defaults to the version (`1.0.0`).
3. Release notes: paste `changelogs/<versionCode>.txt` (section 2).
4. Countries/regions: choose where to distribute.
5. Review, then **Start rollout to Production**. A staged rollout (e.g. 20%)
   lets you watch Android vitals before reaching everyone.
6. Google review usually takes a few hours to several days for a new app.

## 6. After launch

- Watch **Android vitals** (crashes, ANRs) and the **Pre-launch report**.
  Also watch PostHog: Error tracking (crashes) and Activity (feature use).
- For each update: bump `version` (section 2), build, upload to Internal
  testing, smoke test, then promote the same release to Production.
- Regenerate chimes with `python3 tool/generate_chimes.py`. It writes both
  `assets/sounds/` and `android/app/src/main/res/raw/`.

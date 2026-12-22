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

## 2. Every release: build the bundle

1. Bump `version` in `pubspec.yaml`. The number after `+` is the Android
   `versionCode` and must increase with every upload, e.g. `1.0.0+1` then
   `1.0.1+2`.
2. Add release notes as
   `fastlane/metadata/android/en-US/changelogs/<versionCode>.txt`.
3. Check and build:

   ```sh
   flutter analyze
   flutter test
   flutter build appbundle --release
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
flutter build apk --release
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
| Target audience | 18 and over (or 13+). Do not include under-13 unless you want the Families policy requirements. |
| Data safety | No data collected, no data shared. No account creation. |
| Exact alarm permission | No declaration: the app uses `SCHEDULE_EXACT_ALARM`, not `USE_EXACT_ALARM` (Play restricts that to alarm-clock and calendar apps). On Android 14+ it is not pre-granted; the app asks for **Alarms & reminders** after notification permission on the first **Start**, and falls back to inexact alarms if denied. |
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

  Current set, in Play's order: `1_timer` (running), `2_settings`, `3_tags`,
  `4_stats`, `5_history`.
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
- For each update: bump `version` (section 2), build, upload to Internal
  testing, smoke test, then promote the same release to Production.
- Regenerate chimes with `python3 tool/generate_chimes.py`. It writes both
  `assets/sounds/` and `android/app/src/main/res/raw/`.

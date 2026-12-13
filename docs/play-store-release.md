# Google Play Release Guide

How to sign, build and publish `com.harrsh.pomodoro` to Google Play.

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
2. Check and build:

   ```sh
   flutter analyze
   flutter test
   flutter build appbundle --release
   ```

3. Confirm the bundle is signed with the upload key, not the debug key:

   ```sh
   keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab
   ```

   The owner must be the name you entered in step 1, not `CN=Android Debug`.

Output: `build/app/outputs/bundle/release/app-release.aab`. Native debug
symbols are included in the bundle, so Play Console can symbolicate native
crashes.

### Optional: try the release build on a phone first

```sh
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

If a debug build is installed, the signatures differ and the install fails.
Run `adb uninstall com.harrsh.pomodoro` first. **This deletes the app's local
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

## 3. Play Console: app setup (first release only)

**Create app**: App name `Pomodoro: Focus Timer` (max 30 characters), default
language, type **App**, **Free**. Accept the declarations.

**App content** (Policy and programs > App content). Every item must be
complete before you can publish:

| Section | Answer |
| :--- | :--- |
| Privacy policy | Publish `docs/privacy-policy.md` at a public URL (GitHub Pages, Google Sites, or your site) after replacing `<SUPPORT_EMAIL>`. Paste the URL. |
| App access | All functionality is available without special access. |
| Ads | No, the app does not contain ads. |
| Content rating | Run the questionnaire: category **Utility/Productivity**, answer No to all content questions. Expected: Everyone / PEGI 3. |
| Target audience | 18 and over (or 13+). Do not include under-13 unless you want the Families policy requirements. |
| Data safety | No data collected, no data shared. No account creation. |
| Exact alarm permission | Declare `USE_EXACT_ALARM`. Reason: the app is a timer, and the session-end alert is core functionality that must fire on time. |
| Government apps / Financial features / Health | Not applicable / None. |

**Store listing** (Grow users > Store presence > Main store listing):

- **App icon**: `media/store/play_icon_512.png`
- **Feature graphic**: `media/store/feature_graphic_1024x500.jpg`
- **Phone screenshots**: at least 2 (up to 8). Each side must be 320–3840 px,
  and the long side at most 2× the short side. Capture from a phone, then crop
  out the status and navigation bars to 1080×2160:

  ```sh
  adb exec-out screencap -p > timer.png
  sips -c 2160 1080 timer.png
  ```

  Suggested set: Timer idle, Timer running, Stats with a few days of data, Tag
  sheet, Settings.
- **Category**: Productivity. **Contact email**: your support address.
- **Short description** (max 80 characters):

  > A calm, distraction-free Pomodoro timer. Offline, no ads, no account.

- **Full description** (max 4000 characters):

  > Pomodoro is a minimalist focus timer built for deep work.
  >
  > • Focus, short break and long break intervals with automatic round tracking
  > • On-time completion alerts with a gentle chime, even when your phone is idle
  > • Tag your sessions: Deep Work, Coding, Study, Reading, or your own
  > • Stats: today's focus time, daily streak, a 7-day chart, time per tag, and
  >   full session history
  > • Adjustable durations, rounds per cycle, auto-start, keep-screen-awake
  > • OLED-friendly dark design with large, steady numerals
  > • Accessible: TalkBack support, large touch targets, respects reduced motion
  >
  > Private by design: no account, no ads, no analytics, no internet access.
  > Everything stays on your device.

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
3. Release notes, e.g. `First release.`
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

# F-Droid Release Guide

How to publish `com.harrsh.pomodoro` to F-Droid.

F-Droid does not accept uploaded APKs. Its build server clones this repository
at a release tag, builds the APK from source with the recipe in
[fdroiddata](https://gitlab.com/fdroid/fdroiddata), and signs it with
F-Droid's own key. Because the signing keys differ, a user cannot update a
Play install from F-Droid (or the reverse) without uninstalling first, which
deletes their local sessions and settings.

## 1. What the repository already provides

| Requirement | Where |
| :--- | :--- |
| OSI-approved license | `LICENSE` (GPL-3.0-or-later) |
| Store listing (title, descriptions, icon, feature graphic, screenshots, changelogs) | `fastlane/metadata/android/en-US/` |
| No proprietary dependencies (Play Services, Firebase, ads, analytics) | `pubspec.yaml`. Keep it that way: F-Droid rejects them. |
| No Google-encrypted dependency metadata in the APK | `dependenciesInfo { includeInApk = false }` in `android/app/build.gradle.kts` |

The listing files are shared with Google Play (see
`docs/play-store-release.md`). F-Droid limits: `title.txt` 50 characters,
`short_description.txt` 80, `full_description.txt` 4000, each changelog 500.

## 2. Every release: tag the source

F-Droid's update checker watches git tags. A tag is what triggers a build.

1. Bump `version` in `pubspec.yaml`, e.g. `1.0.0+2` then `1.0.1+3`. The number
   after `+` is the Android `versionCode`.
2. Add release notes as
   `fastlane/metadata/android/en-US/changelogs/<versionCode>.txt`, e.g.
   `changelogs/3.txt`. F-Droid shows this text for that version.
3. Check:

   ```sh
   flutter analyze
   flutter test
   ```

4. Commit, then tag that exact commit with `v` plus the version name and push
   the tag:

   ```sh
   git tag v1.0.1
   git push origin master v1.0.1
   ```

   The tag's `pubspec.yaml` version must match the tag name. Never move or
   reuse a tag after F-Droid has built it.

After the app is included (section 3), F-Droid detects the new tag on its
own, usually within a day, and publishes the build a few days later.

## 3. fdroiddata: inclusion request (first release only)

1. Make sure tag `v1.1.0` exists on GitHub (section 2).
2. Create a GitLab account, fork
   [fdroid/fdroiddata](https://gitlab.com/fdroid/fdroiddata), then clone the
   fork with a shallow history (the full repository is large):

   ```sh
   git clone --depth=1 https://gitlab.com/<you>/fdroiddata.git ~/fdroiddata
   cd ~/fdroiddata
   git checkout -b com.harrsh.pomodoro
   ```

3. Create `metadata/com.harrsh.pomodoro.yml`:

   ```yaml
   Categories:
     - Time
   License: GPL-3.0-or-later
   SourceCode: https://github.com/harrsh-in/focus-pomodoro-timer
   IssueTracker: https://github.com/harrsh-in/focus-pomodoro-timer/issues

   AutoName: Pomodoro

   RepoType: git
   Repo: https://github.com/harrsh-in/focus-pomodoro-timer.git

   Builds:
     - versionName: 1.1.0
       versionCode: 3
       commit: v1.1.0
       output: build/app/outputs/flutter-apk/app-release.apk
       srclibs:
         - flutter@3.50.3
       prebuild:
         - export PUB_CACHE=$(pwd)/.pub-cache
         - $$flutter$$/bin/flutter config --no-analytics
         - $$flutter$$/bin/flutter pub get
       scandelete:
         - .pub-cache
       build:
         - export PUB_CACHE=$(pwd)/.pub-cache
         - $$flutter$$/bin/flutter build apk --release
       ndk: 28.2.13676358

   AutoUpdateMode: Version
   UpdateCheckMode: Tags
   UpdateCheckData: pubspec.yaml|version:\s.+\+(\d+)|.|version:\s(.+)\+
   CurrentVersion: 1.1.0
   CurrentVersionCode: 3
   ```

   - `flutter@3.50.3` must match the Flutter version the tag builds with
     (`flutter --version`).
   - `ndk` must match `ndkVersion` in the Flutter SDK's
     `packages/flutter_tools/gradle/src/main/kotlin/FlutterExtension.kt`.

4. Test the recipe locally with F-Droid's build server image (needs Docker;
   on Apple Silicon add `--platform linux/amd64`, which is slow):

   ```sh
   git clone --depth=1 https://gitlab.com/fdroid/fdroidserver.git ~/fdroidserver
   docker run --rm -itu vagrant --entrypoint /bin/bash \
     -v ~/fdroiddata:/build:z \
     -v ~/fdroidserver:/home/vagrant/fdroidserver:Z \
     registry.gitlab.com/fdroid/fdroidserver:buildserver
   ```

   Inside the container:

   ```sh
   . /etc/profile
   export PATH="$fdroidserver:$PATH" PYTHONPATH="$fdroidserver"
   cd /build
   fdroid readmeta
   fdroid rewritemeta com.harrsh.pomodoro
   fdroid checkupdates --allow-dirty com.harrsh.pomodoro
   fdroid lint com.harrsh.pomodoro
   fdroid build com.harrsh.pomodoro
   ```

   `rewritemeta` normalizes the YAML formatting; keep its changes.
   `checkupdates` must report version `1.1.0` / code `3` from the tag.

5. Commit the recipe, push the branch to your fork, and open a merge request
   against `fdroid/fdroiddata` using the **App inclusion** template. Answer
   reviewer comments in the merge request. After merge, the app usually
   appears in the F-Droid client within a few days to a week.

### If the build fails on signing

Without `android/key.properties`, release builds fall back to the debug key
(see `docs/play-store-release.md`). If reviewers ask for an unsigned APK, add
a `prebuild` step to the recipe that removes the `signingConfig` assignment
from `android/app/build.gradle.kts`, rather than changing this repository.

## 4. After inclusion

- New versions need only section 2. `AutoUpdateMode: Version` adds a build
  entry for each new tag by copying the previous one.
- Upgrading Flutter (or its NDK) changes the build toolchain, which the copied
  entry does not know about. Open a merge request to fdroiddata that updates
  `srclibs` and `ndk` for the new version, ideally before pushing its tag.
- Adding any dependency: confirm it is open source and pulls in no Google Play
  Services, Firebase or other proprietary library, or the F-Droid build fails
  its scan.
- Build logs and status: `https://monitor.f-droid.org/builds` and the app's
  page at `https://f-droid.org/packages/com.harrsh.pomodoro/`.

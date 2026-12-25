# Release: Your Browser Steps

Claude does everything on the Mac: version bump, release notes, checks, build,
git tag and push. These are the only steps you do, all in a browser.

## Every release: Google Play

Start by asking Claude to "prepare release". Claude replies with the version,
the `.aab` file path and the release notes text.

1. Open [Play Console](https://play.google.com/console), select
   **Pomodoro: Focus Timer**.
2. Go to **Test and release > Testing > Closed testing > Alpha > Create new
   release**. Once Play grants production access, use **Test and release >
   Production > Create new release** instead.
3. **Upload** the `.aab`. In the file picker press `Cmd+Shift+G`, paste the
   path Claude gave you, press Enter, then **Open**.
4. **Release notes**: paste the text Claude gave you between the `<en-US>` and
   `</en-US>` lines Play shows.
5. Click **Next**. Warnings are fine to ignore; errors are not. Copy any error
   to Claude.
6. Click **Save and publish** (on Production: **Start rollout to Production**).

Google reviews the update, usually within a day. Nothing else to do.

## Once: exact alarm declaration

Needed with the first bundle that has `USE_EXACT_ALARM`. Play shows the form
during the release, or under **App content**.

1. As the core function, choose the option for an **alarm or timer app**. The
   exact words in the form can differ.
2. Paste this text where the form asks why the app needs it:

   ```text
   Pomodoro is a timer app. The user starts a focus session or a break of a chosen length, and the app must alert them at the exact moment it ends, also when the phone is locked or asleep. A late alert would make the timer wrong. Exact alarms are used only for a timer the user started, and pausing or resetting the timer cancels them.
   ```

3. If it asks for a video, give a YouTube link (unlisted works). Record about
   90 seconds: set Short Break to 1m, skip to the break, tap **Start**, lock
   the phone, and wait until the alert comes.
4. Save the form, then go on with the release.

## Once: check the privacy policy link

In Play Console go to **Policy and programs > App content > Privacy policy**.
The URL should be:

```text
https://harrsh-in.github.io/focus-pomodoro-timer/privacy-policy
```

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

## Once: check the privacy policy link

In Play Console go to **Policy and programs > App content > Privacy policy**.
The URL should be:

```text
https://harrsh-in.github.io/focus-pomodoro-timer/privacy-policy
```

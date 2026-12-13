# Release: Your Browser Steps

Claude does everything on the Mac: version bump, release notes, checks, build,
git tag and push, and the F-Droid recipe. These are the only steps you do, all
in a browser.

## Every release: Google Play

Start by asking Claude to "prepare release". Claude replies with the version,
the `.aab` file path and the release notes text.

1. Open [Play Console](https://play.google.com/console), select
   **Pomodoro: Focus Timer**.
2. Go to **Test and release > Production > Create new release**.
3. **Upload** the `.aab`. In the file picker press `Cmd+Shift+G`, paste the
   path Claude gave you, press Enter, then **Open**.
4. **Release notes**: paste the text Claude gave you between the `<en-US>` and
   `</en-US>` lines Play shows.
5. Click **Next**. Warnings are fine to ignore; errors are not. Copy any error
   to Claude.
6. Click **Save and publish** (or **Start rollout to Production**).

Google reviews the update, usually within a day. Nothing else to do.

F-Droid needs nothing per release: it picks up the git tag Claude pushes.

## Once: submit to F-Droid

1. Sign in to [GitLab](https://gitlab.com) with the account whose SSH key is on
   this Mac.
2. Open [fdroid/fdroiddata](https://gitlab.com/fdroid/fdroiddata), click
   **Fork**, choose your username as the namespace, click **Fork project**.
3. Tell Claude your GitLab username. Claude adds the app recipe, test-builds
   it, and pushes a branch named `com.harrsh.pomodoro` to your fork.
4. When Claude says it is pushed, open your fork on GitLab. Click
   **Create merge request** on the banner for `com.harrsh.pomodoro`.
   - Target: `fdroid/fdroiddata`, branch `master`.
   - Description: choose the **App inclusion** template, then tick the boxes
     Claude lists for you.
   - Click **Create merge request**.
5. F-Droid reviewers may comment. Paste each comment to Claude; Claude fixes
   and pushes, and gives you a reply to post if one is needed.

After the merge request is merged, the app shows up on F-Droid within about a
week. Later releases need no F-Droid steps.

## Once: check the privacy policy link

In Play Console go to **Policy and programs > App content > Privacy policy**.
The URL should be:

```text
https://harrsh-in.github.io/focus-pomodoro-timer/privacy-policy
```

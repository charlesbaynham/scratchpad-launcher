# Scratchpad Launcher (personal fork)

Minimal Android launcher: a markdown note on the top half of the home screen, a short text list of apps on the bottom half. Lineage: Olauncher → [mstcgalis/scratchpad-launcher](https://github.com/mstcgalis/scratchpad-launcher) → this fork.

**This fork is just for Charles, so it doesn't need to stay compatible with upstream.** Change or remove whatever suits his phone, a Google Pixel (probably a Pixel 7; not confirmed); other users, devices and languages don't matter. It is permanent and isn't published. `fastlane/`, `TODO.md` and `idea.md` are upstream leftovers, kept only so merges stay clean.

## Commands

Needs JDK 21 and the Android SDK (platform 35, build-tools 35.0.0), found through `ANDROID_HOME` or `local.properties`.

| Task | Command |
| --- | --- |
| Debug APK | `./gradlew assembleDebug` → `app/build/outputs/apk/debug/app-debug.apk` |
| Unit tests (JVM, no device) | `./gradlew testDebugUnitTest` |
| One test class | `./gradlew testDebugUnitTest --tests '*PageSyncTest'` |
| Lint | `./gradlew lintDebug` |
| Install and launch over adb | `just run` |

The `justfile` wraps these. CI (`.github/workflows/build.yml`) runs only on `main`, so run tests and lint before pushing.

## Upstream

Changes flow one way, from upstream to here. Never push, open PRs or issues, or publish releases to `mstcgalis/scratchpad-launcher`. `gh pr create` in a fork targets the parent by default, so always pass `--repo charlesbaynham/scratchpad-launcher`.

To pull updates, run `just sync-upstream` on a branch, resolve conflicts, then test and lint. Merge that PR with a merge commit: squashing loses the shared history and makes the next sync conflict. If the merge brings back these, remove them again:

- the `release` recipe in the `justfile`
- upstream URLs in `Constants.kt` (`URL_GITHUB`, `URL_PRIVACY`), which the About links in Settings use
- install badges and the Support section in `README.md`

If Maven Central returns 429 in a cloud session, retry, or use a Gradle init script (`-I`, kept outside the repo) pointing at `https://maven-central.storage-download.googleapis.com/maven2/`.

## Installing on the phone

- Debug builds have the ID `app.scratchpad.launcher.debug`, so they install alongside a release build, with separate data. Move data across with Settings → Back up / Restore.
- Android only updates an app in place if the signing key matches. The fixed key lives on Charles's home server (`~/keys/scratchpad-launcher/`, certificate SHA-256 `5D:D8:37:BB…82:EC:CC`) and in the GitHub Actions secrets `RELEASE_KEYSTORE_BASE64` and `RELEASE_KEYSTORE_PASSWORD`. `scripts/new-signing-key.sh` created both; never replace the key or commit it, as this repo is public.
- **Install APKs from the "Build APK" workflow**: it runs on every push to `main`, or by hand, and uploads the signed APK as an artifact. For a local signed build, `source ~/keys/scratchpad-launcher/credentials.env` first.
- Builds without that environment, including any made in a cloud session, get a throwaway debug key. Don't hand those over for installing: switching keys needs an uninstall, which **deletes the note and settings**.
- Restore does not bring back the sync folder, and system grants (default launcher, usage access, accessibility service) must be given again.

## Architecture

Kotlin, XML views with view binding, single `:app` module. No Compose, DI, database or `INTERNET` permission. The code namespace is still `app.olauncher`; only the application ID was changed.

`MainActivity` hosts one nav graph (`res/navigation/nav_graph.xml`): `HomeFragment` (start), `AppDrawerFragment`, `SettingsFragment`, `ClockAppearanceFragment`. They share the activity-scoped `MainViewModel`.

- **`data/Prefs.kt`**: all persistent state, in two SharedPreferences files. `app.scratchpad.launcher` holds settings and home apps; `app.scratchpad.launcher.scratchpad` holds note pages and sync state, and is excluded from cloud backup. Keep note content out of the first file.
- **`ui/HomeFragment.kt`**: most customisation lands here: layout, note editing, gestures, keyboard insets, app slots, pages, recents, widget.
- **Note**: `MarkdownMatcher` (parsing) and `MarkdownFormatter` (edits, list continuation) are pure Kotlin. `MarkdownStyler` turns matches into spans; `ui/MarkdownEditText` handles pinch, checkbox and link taps. The stored text is always raw markdown; styling only adds spans.
- **Sync**: `PageSync` is the pure format and three-way merge; `ScratchpadSync` does the SAF I/O on `scratchpad.md`. It runs on resume, pause and page flips, and polls every 3 s while the note is unfocused.
- **App drawer**: `AppDrawerFragment`/`AppDrawerAdapter`. One screen both launches apps and picks them; the `Constants.FLAG_*` argument says which, and `MainViewModel.selectedApp` dispatches on it.

## Gotchas

- **Leaving the activity returns to home.** `onStop`/`onUserLeaveHint` pop to `HomeFragment`. Set `viewModel.isPickingDocument = true` before launching a system picker from a fragment, or its result is lost.
- **Home slots**: 15 stored per page (`Constants.HOME_PAGE_SLOTS`), whatever number is shown. Stored slot = on-screen slot + page × 15. Picker flags 11–15 are taken, so slots 9–15 use flags 209–215 (`homeSlotFlag`/`homeSlot`).
- **Gestures live in three places**: `OnSwipeTouchListener` (background), `ViewSwipeTouchListener` (labels, clock, date) and a `GestureDetector` in `HomeFragment.initScratchpad` (note). A gesture change usually needs all three.
- **The window never resizes for the keyboard.** The note is padded and the toolbar translated using IME insets. Focus and inset handling in `initScratchpad` works around several keyboard bugs; read its comments before changing it, and test on a device.
- **Double tap to lock** clicks the invisible `lock` view; `MyAccessibilityService` recognises it by its content description.
- **Text sizes**: `MainActivity.attachBaseContext` scales every `sp` by `textSizeScale`. The note divides it back out so that its size is independent.
- Phones are locked to portrait; landscape code is for tablets only.
- `minSdk` is 24, so guard newer APIs with `Build.VERSION.SDK_INT`, as existing code does.

## Adding a setting

1. A property in `Prefs.kt`. Its key and type are persisted and written to backups, so don't change either later.
2. A row in `res/layout/fragment_settings.xml`, copied from a similar one.
3. In `SettingsFragment.kt`: add the view to the list in `initClickListeners`, a branch in `onClick` (use `pick(...)` for choices), and a `populate…` call from `onViewCreated`.
4. Read it in the relevant screen. The home view is rebuilt on return from Settings, so no refresh event is usually needed.

Settings → Back up / Restore (`helper/Backup.kt`) picks it up automatically: the backup holds every setting, home apps and all note pages.

## Conventions

- Put logic in pure Kotlin helpers with JVM tests, as with `PageSync` and `MarkdownMatcher`. There are no instrumented tests, so UI changes need checking on a device or emulator; say so if you couldn't.
- Sync and backup handle the user's only copy of the note. Add tests with any change there.
- Comments explain why. A `ponytail:` comment marks a deliberate shortcut and when to revisit it.
- New strings go in `res/values/` in English only; upstream leaves them untranslated.
- Commits follow `type(scope): summary`, e.g. `fix(sync): …`.
- Diverge from upstream freely when a change calls for it. Charles still pulls its updates occasionally, so skip renames and reformatting that gain nothing.
- GPLv3: keep licence and attribution.

Act as a senior tech lead and architect. Make minor decisions yourself and state each in one line. If you are uncertain about a decision, ask before acting.

## Product

Offline-first, dark-mode Pomodoro & Focus Timer for Android in Flutter (v1). No backend, accounts or ads. Sessions, tags and settings stay on the device. The only network use is anonymous Firebase Analytics and Crashlytics, only after the user says yes on first launch (off until then), changeable in Settings. Never send PII (tag names, free text, user ids) in events.

- **Structure:** feature-first (`lib/core/`, `lib/features/timer/`, `lib/features/stats/`, `lib/features/settings/`). Pure Dart domain logic, separate from Flutter widgets and platform services.
- **Specs.** Read and follow before implementing or changing a feature:
  - `docs/ui-design.md`: layout, colors, contrast ratios, typography, accessibility.
  - `docs/database-and-state.md`: SQLite schema, Dart domain models, timer state machine.

## Engineering Rules

1. **Monotonic timing:** Compute remaining time from `targetEndEpochMs` and current epoch time. Never decrement a UI tick counter.
2. **Persist on transitions:** Save `timer_snapshot` to SQLite on state transitions only, not on every UI tick.
3. **Strict contrast and touch targets:** Honor all color tokens, contrast ratios, `48dp` minimum touch targets, tabular numerals, and reduced-motion and TalkBack rules in `docs/ui-design.md`.
4. **Contextual permissions:** Request notification permission on the first `Start` tap, not at launch.

## Commands

- Full gate: `bash scripts/check.sh` (analyze, then test).
- Analyze: `flutter analyze`
- Test: `flutter test`
- Run on Android: `flutter run`
- Release AAB: `flutter build appbundle --release`

## Every code change

- **Skill first:** Load the `karpathy-guidelines` skill with the Skill tool before writing, reviewing or refactoring code, and follow it. No exceptions, however small the change. If the skill is not available, stop and tell the user before writing any code.
- **Errors:** Fix every error, whoever caused it. Never call an error pre-existing. Analyzer errors, build failures and failing tests block "done".
- **Code size:** Write the least code that does the job.
  - No dead code: unused code, branches, imports, types, files.
  - Remove what your own change makes unused, in the same change.
  - Before finishing, read your diff and shorten it, as long as it stays readable.
  - Add a helper or type only when it is used twice or a test needs it.
  - Tests are short too: shared fixtures, one case per rule.
- **Package versions:** Ask before pinning or overriding a version (`dependency_overrides`, exact versions in `pubspec.yaml`), even to fix a warning.
- **Scope:** Do not add tools, plugins, MCP servers, docs or READMEs unless asked.

## Serena

Serena MCP is set up (Dart language server, `.serena/project.yml`). Use it for code files instead of Read, Edit and search.

- Serena tools are deferred. Load them with ToolSearch, then call `initial_instructions` once for the session id. All calls go through `serena_repl` as `s.<facade>.<method>`. Line numbers are 0-based.
- Read code: `lsp.get_symbols_overview` first, then `lsp.find_symbol` and read only the bodies you need. Usages: `lsp.find_referencing_symbols`.
- Edit code: `edit.replace_symbol_body` and `edit.insert_*_symbol` for whole symbols, `edit.replace_content` (`mode="literal"`) for a few lines. Rename or delete: `lsp.rename_symbol`, `lsp.safe_delete_symbol`. After an edit: `lsp.get_diagnostics_for_file`.
- A hook (`.claude/hooks/block-grep.sh`) blocks the Grep tool and `grep`, `egrep`, `fgrep`, `rg`, `ag`, `ack`, `git grep`, `sed` in Bash. Use `fs.search_for_pattern` (text), `fs.find_file` (names), `fs.read_file` (read).
- Use the built-in tools for config, YAML, JSON, markdown, logs, git, build and test commands.
- If Serena fails or returns nothing, fall back to the built-in tools and say so.

## Memory

Serena memory is the only project memory. Claude auto memory is off. Read `mem:core` first.

- Save only verified facts that code does not show: business rules, product decisions, constraints, and why a choice was made.
- Do not save code details, history, one-off task notes, or anything already in a memory. Update an existing memory instead of adding a duplicate.
- After a task, if the user decided something new or changed an earlier decision, write or update the memory in the same turn. Do not ask first.
- A changed decision replaces the old text. Delete wrong or stale memories.
- After a change, say in one line what was saved, then run `serena memories check`.

## Release

When asked to create a new build or release:

1. Find what changed: `git log <latest v* tag>..HEAD`.
2. Write user-facing notes to `fastlane/metadata/android/en-US/changelogs/<versionCode>.txt` (max 500 characters, no commit IDs). Update the listing text and screenshots in `fastlane/metadata/` if the UI or features changed.
3. Bump `version` in `pubspec.yaml`: minor or patch name as fits, `versionCode` always +1.
4. Run `bash scripts/check.sh`, build the AAB, and confirm it is not debug-signed (`keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab`).
5. Commit, tag `v<versionName>`, push `master` and the tag. Never move a pushed tag.
6. Give the user the `.aab` path and the notes. They publish via `docs/release-manual-steps.md`.

## Working style

- Read only what the task needs. Do not re-read files you just edited.
- Prefer small edits over rewriting whole files.

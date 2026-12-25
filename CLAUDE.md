Act as a senior tech lead and architect. Make minor decisions yourself and state each in one line. If you are uncertain about a decision, ask before acting.

## Product

Offline-first, dark-mode Pomodoro & Focus Timer for Android in Flutter (v1). No backend, accounts or ads. Sessions, tags and settings stay on the device. The only network use is PostHog (EU servers) for usage events and crash reports, only after the user says yes on first launch (off until then), changeable in Settings. The same GDPR rules apply to every user. Never send PII (tag names, free text, user ids) in events. When the data sent changes, update `docs/privacy-policy.md` in the same change.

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

- Full gate: `bash scripts/check.sh`. It formats the code, then runs the analyzer and tests, and lists every failed step. Every line in `lib/` must run in a test (100% line coverage). Never run two `flutter test` commands at the same time: they break each other's build files.
- Analyze: `flutter analyze`
- Test: `flutter test`
- Run on Android (release build): `bash scripts/dev.sh`. Hot reload (debug build): `bash scripts/dev.sh --hot`.
- Release AAB: `flutter build appbundle --release --dart-define-from-file=.env`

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
- **Format and lints:** `dart format` and `analysis_options.yaml` (flutter_lints plus stricter rules). Never hand-format.

## Structure

Each thing has one job and one home.

- One job per file, one widget per file, named after what it holds. A file that does two jobs is split.
- Screens only compose widgets. Queries, rules, mapping and formatting live in `data/`, `domain/` or a controller, never inside `build`. Prefer small widget classes over `_build*()` methods.
- Code used by two or more features moves to `lib/core/` (shared widgets in `lib/core/widgets/`, shared models in `lib/core/domain/`). A feature never imports another feature, and `lib/core/` never imports a feature. `lib/app_shell.dart` wires them together.
- One source of truth. Colors, text styles, sizes and theme values come from `lib/core/theme/`, dates and time formats from `lib/core/utils/`. Never repeat a literal or copy a mapping.
- Before writing a literal, widget, style or helper, search for an existing one and reuse it. Repeated twice means it gets a named home.
- Use the framework or library tool first. Write your own only when none fits.
- Found a repeat or a misplaced file outside the change? List it.
- Before "done": search the repo for each literal and helper you added, and report what you centralized.

## Naming and code safety

- Full words that state intent, loop indexes and lambda parameters included: `index`, `session`, `database`, not `i`, `s`, `db`.
- Boolean locals and private fields start with `is`, `has`, `can` or `should`. Public widget parameters follow Flutter instead (`selected`, `enabled`).
- Comment only the why: a user choice, a constraint, a platform quirk.
- A one-paragraph comment is always `//`, also above a declaration. `///` only for a doc comment with several paragraphs.
- Never hard-wrap a comment or a string. Each paragraph is one line. Same for comments in YAML and in `android/`.
- No `!` on a nullable value. Use a pattern or a local copy. In tests use `present()` (`test/helpers/present.dart`).
- After every `await` in a widget, check `mounted` or `context.mounted` before `setState` or `context`.
- Dispose every controller, focus node and subscription in `dispose`.
- No secrets in code. `android/key.properties` and `.env` never go in git.

## Serena

Serena MCP is set up (Dart language server, `.serena/project.yml`). It needs version 2 or newer. Use it for code files instead of Read, Edit and search.

- Serena tools are deferred. Load them with ToolSearch, then call `initial_instructions` once for the session id. All calls go through `serena_repl` as `s.<facade>.<method>`. Line numbers are 0-based.
- Read code: `lsp.get_symbols_overview` first, then `lsp.find_symbol` and read only the bodies you need. Usages: `lsp.find_referencing_symbols`.
- Edit code: `edit.replace_symbol_body` and `edit.insert_*_symbol` for whole symbols, `edit.replace_content` (`mode="literal"`) for a few lines. Rename or delete: `lsp.rename_symbol`, `lsp.safe_delete_symbol`. After an edit: `lsp.get_diagnostics_for_file`.
- A hook (`.claude/hooks/block-grep.sh`) blocks the Grep tool and `grep`, `egrep`, `fgrep`, `rg`, `ag`, `ack`, `git grep`, `sed` in Bash. It also blocks `cat`, `bat`, `head`, `tail`, `less`, `more`, `nl` and `awk` on code files and memories. Use `fs.search_for_pattern` (text), `fs.find_file` (names), `fs.read_file` (whole file), `mem.read_memory` (memories).
- A hook (`.claude/hooks/guard-serena-repl.sh`) blocks shell commands, direct file access, secret files and regex mode in `serena_repl`. Use only the facades of `s` in it.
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

<!-- posthog:setup:start -->
## PostHog

This folder sends data to PostHog project 417671 on https://eu.posthog.com, set in `posthog.json`. Start PostHog tasks with these commands:

- Adding tracking for a new feature: `hog skills read instrument-product-analytics`
- Feature flags and experiments: `hog skills read instrument-feature-flags`, `hog skills read instrument-experiments`
- Debugging errors (error tracking): `hog skills read instrument-error-tracking`
- Logs, metrics, and tracing (APM): `hog skills read instrument-logs`, `hog skills read instrument-metrics`, `hog skills read instrument-tracing`
- Querying data from other tools (data warehouse): `hog skills read instrument-data-warehouse`
- Tracking how agents use an MCP server (MCP analytics): `hog skills read instrument-mcp-analytics`
- Checking metrics or answering product questions: pass the HogQL on stdin, as in `hog query run - < query.sql` (see `hog skills search query data` for how to write HogQL)
- Sending PostHog's browser requests through the app's own domain (reverse proxy): `hog skills read instrument-reverse-proxy`
- Anything else: `hog skills search <keywords>`
<!-- posthog:setup:end -->

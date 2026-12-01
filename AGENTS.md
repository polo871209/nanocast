# Nanocast

A native macOS menu-bar launcher: fuzzy app launcher, global and per-app hotkeys, a text/image
clipboard history, an inline calculator, a floating note, file search, window management, an emoji
picker, a screenshot tool and on-screen drawing.
SwiftUI + AppKit, running as an accessory with no Dock icon (`LSUIElement`). Zero third-party
dependencies.

## Posture: modern-first, always

**Nanocast supports macOS 27 and later, on Apple silicon only.** Swift 6+ with complete
strict concurrency is required. Prefer the latest Swift patterns and modern Apple APIs.

Prefer current APIs and language features:

- **Prefer the modern Apple API**, always. Observation over `ObservableObject`. `SMAppService` over
  login-item shims.
- **Prefer synchronous code.** Keep short UI and state operations synchronous on `@MainActor`.
  Introduce concurrency only for genuinely asynchronous operations or blocking work that must leave
  the main actor. Shared state alone does not justify `async`, a `Task`, or an actor. Preserve
  synchronous callback returns and event ordering. When concurrency is needed, prefer structured
  concurrency with clear ownership and cancellation. Strict concurrency checking enforces safety;
  it does not require making operations asynchronous.
- **Migrate, never wrap.** Adopt modern replacements directly and delete obsolete call sites. Do not
  keep wrappers that only preserve an old spelling.
- **A deprecated API is a defect**, not a warning to live with.
- **Verify API and language-feature availability** against the SDK and compiler used by the build
  and CI. Every macOS 27 API is available unconditionally: no `#available` check or OS-version branch.
- **No compatibility layers, legacy workarounds or obsolete patterns.** No migration scaffolding,
  support below macOS 27, an Intel slice, or speculative fallbacks. Keep the implementation direct.

Carbon is a deliberate capability-gap dependency rather than inertia: nothing modern registers a
system-wide chord, and HIToolbox's TIS APIs remain the public input-source mechanism. Full reasoning in
[standards.md](docs/standards.md#posture).

## Where things are

| Folder                          | Holds                                                                                |
| ------------------------------- | ------------------------------------------------------------------------------------ |
| `Nanocast/App/`                 | `@main`, the process roles, `AppDelegate`, `AppCore` (the composition root)          |
| `Nanocast/DesignSystem/`        | shared visual primitives; `Theme.swift` is the only design-token source              |
| `Nanocast/Platform/`            | system shims: `Permissions`, `AppPaths`, `Signposts`, `NotificationToken`, …         |
| `Nanocast/Palette/`             | the palette shell: panel, window controller, `RootPaletteView`, `PaletteScreen`      |
| `Nanocast/Windows/`             | the non-palette AppKit surfaces: `Dialog/`, `HUD/`, `About/`, `AppWindowController`  |
| `Nanocast/Features/`            | one folder per feature, with subfolders for larger areas such as `WindowManagement/` |
| `Sources/`                      | Swift libraries shared by the app and its helpers                                    |
| `Helpers/`                      | one folder per embedded helper executable                                            |
| `Packages/`                     | independent Swift packages with their own sources and Swift Testing suites           |
| `Tests/NanocastTests/`          | app suites in `Features/` and shared areas, with `Support/` and `Fixtures/`          |
| `Tests/NanocastEndToEndTests/`  | Xcode UI automation grouped by feature, run with the `NanocastEndToEnd` scheme       |
| `Scripts/`                      | data generators, packaging, linting and formatting tools                             |
| `Casks/`                        | the Homebrew cask; this repo is its own tap and `release.yml` bumps it               |

| Read it before you                                         | Doc                                                          |
| ---------------------------------------------------------- | ------------------------------------------------------------ |
| change how anything is wired or owned                      | [architecture.md](docs/architecture.md)                      |
| write Swift: naming, style, concurrency, budgets, comments | [standards.md](docs/standards.md)                            |
| claim a change is done                                     | [testing.md](docs/testing.md)                                |
| build, run or regenerate data                              | [development.md](docs/development.md)                        |
| add or restyle any view                                    | [ui.md](docs/ui.md)                                          |
| touch one feature's internals                              | [features/](docs/features/) (each opens with its invariants) |
| package or ship a build                                    | [release.md](docs/release.md)                                |

## Non-negotiables

Never break these without an explicit task to do so. Anything feature-specific lives in that
feature's doc, under its own `## Invariants`.

- **`AppCore` is the sole owner.** New long-lived state goes on `AppCore`, wired in `load()` when
  Settings' own process needs it too and in `start()` otherwise, never a competing singleton. Views
  reach a feature's **coordinator** through `@Environment`, not `AppCore`.
- **A role is Nanocast, and the main app is the hub.** A `ProcessRole` runs this executable with
  Nanocast's privacy grants, Keychain items and preferences, so only Nanocast's own code runs in one,
  never anyone else's. Every other process links to the main app and to no other. A store a Settings
  pane writes outside `UserDefaults` is a `SharedDomain`, or the main app writes its stale copy back.
  See [architecture.md](docs/architecture.md#processes).
- **Feature models and package sources may not import AppKit, SwiftUI or Cocoa**, nested `Model/`
  folders included. They take every environment fact (clock, filesystem, home directory, rates) as an
  injected parameter, which lets a suite test them deterministically. The `model_purity` rule in
  `.swiftlint.yml` fails `./Scripts/lint.sh` on such an import; keep it covering a model you move.
- **Swift 6 language mode: data-race violations are hard errors.** Write `@MainActor` on a type by default, because the compiler default stays `nonisolated`. Model values shared across isolation boundaries are `Sendable`, and exclusive ownership transfer uses `sending`. Approachable concurrency is on, so a `nonisolated` async function runs on its caller's actor. Mark one that blocks or computes `@concurrent`, and use `Task.detached` when an independent task is needed. Do not add a second actor.
- **Async results can become stale across suspension.** Before applying them, validate cancellation,
  operation identity and destination where they can change. Long-lived work has an owner and teardown;
  detached or callback-backed work owned by a caller follows that caller's cancellation.
- **Dark is the baseline, and a colour's dark branch is the literal it always was.** `Theme.Colors`
  resolves per appearance through `ramp`/`adaptive`; every dark value is the `Color.white.opacity(…)`
  the forced-dark build shipped, restated rather than re-derived. Retune a light branch freely; change
  a dark one only when the task is to change Dark. `AppAppearance` drives `NSApp.appearance`, and
  `.system` maps to `nil` so AppKit follows macOS on its own.
- **Nanocast presents its own dialogs, never `NSAlert` or a system popover.** A question
  goes through `DialogController`, a report through a HUD via `HUDPresenter`. The Settings window is
  the one exception: a stock titled window, its panes ask with SwiftUI's `confirmationDialog` or
  `alert`, which present as a sheet on it.
- **A networked feature fetches on a private `.ephemeral`, `urlCache = nil` session**, never
  `URLSession.shared`, so its own cache file stays the only copy on disk. `CurrencyRateStore` is the
  reference: copy it rather than inventing a second shape. A flag that grants a capability is never
  carried by a backup or by `settings.json`: `clipboardTextSearchEnabled` is excluded from settings
  backups so an import cannot turn on background text recognition.
- **`AppEntry.Kind` is the only thing that says what an entry is.** One case per launcher section and
  per `VisibilityStore` category; never re-derive a category by sniffing an entry ID. Which _pane_
  lists a command is a separate fact, and `SettingsTab.ownedCommands` is the only place that states it.
- **Generated files are never hand-edited.** `EmojiData.generated.swift` comes from
  `node Scripts/gen-emoji.js`, `CurrencyData.generated.swift` from `node Scripts/gen-currencies.js`,
  and `CountryZoneData.generated.swift` from `node Scripts/gen-countries.js`.
- **`DesignSystem/Scrolling/EdgeDissolve.swift` and `ThinScrollbar.swift` are off-limits.** Both are
  tuned by eye against the palette's floating bars, so any edit is a visual regression. Needing to touch
  one to fix a scroll bug means the real fix belongs elsewhere.

## Conventions worth knowing up front

- **Nanocast is English only.** Write user-facing text as plain literals, never `String(localized:)` or a
  string catalog. See [standards.md](docs/standards.md#language).
- **Every symbol icon comes from the icon pack.** Settings tabs, system actions and built-in commands
  pair an SF Symbol with an `IconTint` in their catalog; a user-made item keeps its symbol and takes its
  feature tab's tint. All draw as `IconTile`. To add one, follow
  [ui.md#adding-an-icon](docs/ui.md#adding-an-icon).
- **A new preference also gets a `SettingsFileKey`** and its binding in `SettingsFileSchema`, so the
  `settings.json` mirror carries it; the exhaustive switch fails the build until it is bound.
  See [settings-file.md](docs/features/settings-file.md).
- **A type's suffix says what it _is_**: `Store`, `Coordinator`, `Controller`, `Manager`, `Engine`,
  `Policy` and the rest each name a specific responsibility. **Semantic correctness always wins over
  suffix consistency:** pick the suffix that describes the type honestly, add a new one when none fits,
  and never rename a well-named type just to match the table.
  Full table: [standards.md#naming](docs/standards.md#naming).
- **Comments are rare, one line, and explain the _why_**: the gotcha or invariant, never the what.
  **Never two in a row, never extended into a block**: if one line can't carry it, name a function,
  constant or type instead. Cap 100 characters, delete rather than update, and never comment a change
  you just made. Nothing lints this; get it right the first time.
  Full rules: [standards.md#comments](docs/standards.md#comments).
- **Debug builds are their own channel** (`Nanocast Dev.app` / `com.nanocast.app.dev`), so a local run
  never shares prefs, caches, TCC grants or the login item with an installed copy. Anything newly
  persisted must stay keyed by `Bundle.main.bundleIdentifier`.
- **Tests are Swift Testing suites** (`@Suite`, `@Test`, `#expect`). Xcode hosts `NanocastTests` in the
  Debug app. SwiftPM runs them against the same sources as a library. Each package owns its tests,
  which also run in the shared Xcode scheme. UI automation uses Swift Testing and XCUIAutomation
  in the separate `EndToEnd` configuration. A suite never touches state the machine shares: no `UserDefaults.standard`, `NSPasteboard.general` or real `AppPaths`; scratch state is the
  suite's own. See [testing.md](docs/testing.md#writing-a-suite).
- **Xcode owns signing and app packaging.** Keep the committed `Nanocast.xcodeproj` and the root
  `Package.swift` in sync when changing targets, dependencies or resources. Xcode's synchronized
  folders and SwiftPM pick up new Swift files automatically. Keep independent packages under
  `Packages/`.

## Before you finish

Follow the [definition of done](docs/testing.md#definition-of-done) for the files you changed.

- For app, package and test changes, run the full suite and `./Scripts/lint.sh` once on the final
  inputs. The test action builds Debug. Check its output for **no new warnings**.
- Keep `build/DerivedData` for normal builds. Use `test-without-building` only with matching test
  products. Reuse passing results when the inputs are unchanged.
- Check documentation and tooling changes directly. Fix any docs made inaccurate in the same commit.
- The change is folded into the fork commit it belongs to, without asking: `git commit --fixup=<commit>`, then `GIT_SEQUENCE_EDITOR=true git rebase -i --autosquash <snapshot>`, where `<snapshot>` is the `Rename upstream <sha> to Nanocast` commit. A new feature gets its own `feat` commit. Pushing stays with the human.

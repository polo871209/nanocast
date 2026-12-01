# Architecture

How Nanocast is wired together. Per-feature internals live in [features/](README.md#features);
conventions for writing new code live in [standards.md](standards.md).

## The layering

Independently of the folder tree, every mature subsystem has converged on the same four layers, and the
test suites and the purity check in `./Scripts/lint.sh` are what hold them apart.

```
┌─ PURE ─────────────────────────────────────────────────────────────────────┐
│ Foundation only. No AppKit, no clock, no network, no filesystem. Every     │
│ environment fact is an injected parameter.                                 │
│ ⇒ Tested as shipped by a suite, so it cannot drift.                        │
│                                                                            │
│ SearchRelevance · LauncherMatch · EntryNaming · ScriptRomanization ·       │
│ LauncherOrder · LauncherSuggestions · LauncherRankingStore · SearchScopes · │
│ FileSearch{Query,Result,Scope} ·                                           │
│ CalculatorEngine · EmojiCatalog · EmojiGridGeometry · SystemAction ·        │
│ VolumeLevel ·                                                              │
│ WindowCommand · WindowPlacementEngine · WindowActionMemory · WindowLayout/* ·      │
│ CustomWindowSize{,Store} · Room/* ·                                        │
│ Uninstall{Target,SearchRoot,Rules,Protection,Plan} ·                       │
│ LinkDestination · Notes/Model/* ·                                          │
│ ShellCommandRunner · DoubleTap{Modifier,Detector} · ClipboardStore ·       │
│ RaycastDecoder · Scrypt · AppSettingsKey · SettingsBackupCoverage          │
│ SettingsFile{JSON,Key,Value,Format,Binding,Issue,Identity} ·               │
│ HotKeySpelling · WindowManagementFileFormat ·                              │
│ MenuSearch{Item,Shortcut,Query,TreeNode,SnapshotPolicy,Target} ·           │
│ WindowSwitch{Entry,Order,Chord,Grid,FallbackPolicy} ·                      │
│ Screenshot/Model/* · ScreenDraw/Model/*                                    │
└──────────────────────────────────┬─────────────────────────────────────────┘
                                   │ consumed by
┌─ EFFECT ─────────────────────────▼─────────────────────────────────────────┐
│ All platform I/O, one folder per feature.                                  │
│ AppIndex · FileIndexer · SettingsPaneScanner ·                             │
│ AXWindowAccess · AXScreens · WindowInventory · WindowLayoutRunner ·        │
│ RoomWindowSweep · RoomRunner ·                                             │
│ IconCache · WindowMover · UninstallScanner · UninstallRunner ·             │
│ SystemActionRunner · NotesRepository · CurrencyRateStore ·                 │
│ Paster ·                                                                   │
│ HotKeyCenter · HyperKeyTap · KeyboardRemapper · ModifierTapMonitor ·       │
│ SecureInputMonitor · RunningAppsMonitor ·                                  │
│ CameraSession ·                                                            │
│ AXMenuAccess · WindowSwitchSweep · WindowSwitchTap ·                       │
│ WindowPreviewCapture · AppRecencyMonitor ·                                 │
│ SettingsFileRepository · SettingsFileMonitor ·                             │
│ WindowManagementSettingsFile · DisplayCapture · WindowFrameProvider ·      │
│ WindowCapture · AnnotationPainter · AnnotationText · MosaicSource ·        │
│ ScreenshotRenderer · ScreenshotOutputRunner · ScrollFrameCapture ·         │
│ ScrollFrame · ScrollStitchFile · AutoScrollRunner ·                        │
│ ScreenRecordingRunner                                                      │
└──────────────────────────────────┬─────────────────────────────────────────┘
                                   │ published through
┌─ OBSERVABLE STATE ───────────────▼─────────────────────────────────────────┐
│ @MainActor @Observable stores, sessions, indices and state types           │
└──────────────────────────────────┬─────────────────────────────────────────┘
                                   │ rendered by
┌─ VIEW ───────────────────────────▼─────────────────────────────────────────┐
│ SwiftUI screens, views and each feature's coordinator: declarative, thin   │
└────────────────────────────────────────────────────────────────────────────┘
```

Larger features group related work together and use the following directories where useful.

- **`Model/`: pure.** Foundation only, plus SQLite3 or CoreGraphics where the data demands it.
  Everything from the environment is **injected**: `CalcEngine` takes `now` / `calendar` / `rates`,
  `LauncherRankingStore` takes `now` and its file URL, `WindowActionMemory` takes `now` as a parameter,
  `UninstallRules` is handed directory _names_ rather than URLs, and `LinkDestination` is handed the
  home directory. This is the layer that **decides** things.
- **`Service/`: effects.** Stores, monitors, runners, scanners and AppKit glue. Every `AXUIElement`
  call, `CGEventTap`, `NSWorkspace.open`, `URLSession` request, `FileManager` walk and CoreAudio read
  lives here. This is the layer that **does** things.
- **`UI/` and `Settings/`: views**, plus the feature's coordinator. Declarative, thin, holding no policy.

The rule is checkable, which is the point: **a file under `Model/` may not import AppKit, SwiftUI or
Cocoa**, and the `model_purity` rule in `.swiftlint.yml` fails `./Scripts/lint.sh` when one does. A `Model/` type that a suite cannot build without the
running app is the signal that an effect leaked into the decision layer.

The boundary keeps effects out of decisions: `CalcEngine.evaluate` is handed a finished
`CurrencyRates?` rather than reaching for one, which is what keeps it Foundation-only and testable.
Confirmation gates live in the coordinator, never in the runner, which is why `ShellCommandRunner`
and `SystemActionRunner` stay testable without a UI while the "are you sure?" step still cannot be bypassed.

Each `PaletteScreen` supplies its selectable rows in visible order. `PaletteState` clamps the
selection to that row count. The shared primitives in `DesignSystem/` and system shims in
`Platform/` may not depend on a feature.

## Local packages

The [root package](../Package.swift) compiles the app sources as a library for indexing and tests.
Only Xcode builds the app entry point, which requires the signed bundle's identity and Info.plist.
Both build systems compile the two helper executables and link the same shared libraries.
`FileIndexing` owns the index format, crawler and queries. `ProcessIO` handles length-prefixed
messages between the app and its other processes.

Each local package owns its tests. The root manifest points to those same test directories so
SwiftPM and VS Code can run the app and the package together. The `Nanocast` scheme includes
each package’s test target directly. The root manifest also exposes `NanocastEndToEndTests` for
discovery. Selecting a UI test runs it in Xcode’s [isolated app](testing.md#end-to-end-ui-tests).

- [CalculatorEngine](../Packages/CalculatorEngine/Package.swift) owns evaluation, number formatting,
  clock formatting and the generated tables. The app supplies the clock, calendar, regional
  preferences and rate snapshot. It also owns history and network access.

## Single-owner core

`AppCore.shared` (`App/AppCore.swift`) is a `@MainActor` singleton owning every long-lived thing in the
app: the stores (`AppIndex`, `ClipboardStore`, `CustomCommandStore`, `FavoritesStore`,
`VisibilityStore`, `AliasStore`, `LauncherRankingStore`, `CalculatorHistoryStore`, `CurrencyRateStore`,
`FrequentEmojiStore`), the managers and monitors (`ClipboardManager`, the opt-in `ClipboardTextIndexer`,
the `SettingsFileRepository`, `HotKeyManager`, `HyperKeyManager`,
`RunningAppsMonitor`), the shared state (`AppSettings`, `PaletteState`, `FileSearchSession`,
`MenuSearchSession`, `UninstallSession`), `NotesStore`, the feature coordinators, and the window controllers.

`AppDelegate.applicationDidFinishLaunching` calls `AppCore.shared.start(launchedByUser:)` and nothing
else; the delegate only reads the launch Apple Event to tell a plain open from a login-item or URL
launch. That is the one wiring point, and `start` reads as the app's whole boot sequence in one screen.

**Feature actions live on that feature's coordinator, and a view must never reach past a coordinator
into a store to mutate it.** That is the rule; `AppCore` holds only the closure wiring that connects a
hotkey to a coordinator. Views inject `AppCore` through `@Environment` and use it as the _locator_ for
those coordinators — `core.customCommandCoordinator.deleteCustomCommand(…)` is the shape, and the alternative
is injecting fifteen coordinators separately for no gain. Reading a store off `AppCore` to render it is
fine too; deciding something with one is what the rule forbids. `showNotice`, `confirm`,
`reportFailure`, `showMessage` and `pickVolume` are forwarders on `AppCore` itself, so
`DialogController` and `MessageHUDController` stay single-owned.

New long-lived state belongs on `AppCore`, wired in `load()` when Settings' own process needs it too,
otherwise in `start()`. Do not create a competing singleton: this is a singleton, not a container.

`start(launchedByUser:)` is the main app's boot: `load()` (preferences applied, stores read, hotkey bindings
loaded, nothing registered, tapped or polled), then everything that runs an engine. `startSettings()` is
the Settings process's: `load()` plus its line to the main app. Neither role checks the other's at run
time; the split is the boundary.

Clipboard text recognition runs outside the process. `AppCore` owns the indexer;
the stateless `ClipboardTextWorker` runs one bundled `ClipboardTextHelper` per item, from
`Contents/Helpers`, and reaps it before returning. Vision's and PDFKit's allocations therefore belong
to a process that exits, and the helper (which has no database, clipboard or settings access) is
handed an input path and answers with bounded text down a pipe. Its `thumbnail` mode writes the
clipboard's downscaled image copies, so a full-size decode stays out of the app unless that fails.
The screenshot's Copy Text uses the same worker and helper.

## Entry points and windows

`NanocastApp` (`@main`) declares
only Nanocast's own `MenuBarExtra`, inserted by one preference; everything else visible is driven
imperatively from AppKit.

- **Command palette**: a borderless floating `NSPanel` (`Palette/PalettePanel.swift`) hosting SwiftUI
  via `NSHostingView`, managed by `PaletteWindowController`. It toggles between a compact bar and the
  full launcher by resizing the window. The controller **solely** owns the frame, resolved once per show
  to a top-left anchor so it grows downward, and the hosting view sets `sizingOptions = []` so SwiftUI
  never drives the window size; without that the hosting view resizes the panel to fit content and the
  top edge drifts on the compact↔expanded swap. The panel auto-dismisses on `windowDidResignKey`,
  unless a modal panel holds key.
  See [features/palette.md](features/palette.md).
- **Settings**: runs in its own process, so its memory leaves when the window closes. See
  [The Settings process](#the-settings-process).
- **Onboarding**: a titled `NSWindow` in `Windows/AppWindowController.swift`, owned by
  `OnboardingCoordinator`. SwiftUI `Window` scenes are unreliable for accessory apps, so this is
  deliberate. Its lifecycle is independent of the palette's in both directions, and it stays accessory
  rather than registering Dock ownership, so closing it can open the palette without an
  activation-policy change stealing focus. Closing is Skip: Get Started and the close button both
  land in the launcher and mark onboarding done, so a quit partway shows it again from the start.
  Settings › General › Welcome guide replays it.
- **Notes**: a persistent, titled, non-activating `NotesPanel` managed by `NotesWindowController`.
  Its height fits the note up to 860pt and AppKit autosaves the frame; its TextKit 2 editor renders
  Markdown over the literal source, switches among local Markdown files and stays visible on focus
  loss. The displayed string is the canonical file source; there is no source/display mapping.
  See [features/notes.md](features/notes.md).
- **The main menu**: shaped by `NanocastApp`'s `.commands`, which drops Quit. It is only ever on
  screen while a titled window is open, so it is those windows' menu bar. It must stay declarative.
  Settings' process declares its own, in `SettingsApp`, which rebinds ⌘Q to close Settings.
- **Dialogs**: borderless `DialogPanel`s driven by `DialogController`, the app's only presenter for
  confirmations, failure reports and value prompts outside Settings, whose panes ask with SwiftUI's
  sheet-style `confirmationDialog` or `alert`. Presentation is `async`, so nothing blocks the main
  actor, and the presenter refuses a second dialog while one is up; that, not a flag, is what stops a
  held hotkey stacking dialogs.
- **The camera** — a borderless, non-activating `CameraPanel` at `.floating` over one
  `CameraSession`, driven by `CameraCoordinator` on `AppCore` for the `Open Camera` command. See
  [features/camera.md](features/camera.md).
- **The screenshot overlay** covers each display with one borderless, non-activating `ScreenshotPanel` at `.screenshot`, above the menu bar, for the life of one capture. `ScreenshotCoordinator`, owned by `AppCore`, owns the session and the `ScreenshotOverlayController` that shows it. It also owns `PinController`, whose pins are non-activating `PinPanel`s at `.floating` that outlive the capture, and at most one `ScrollCaptureController`, which replaces the overlay during a scrolling capture with a click-through border and a key bar, both `LiveCapturePanel`s at `.screenshot`. When it ends, a new session and overlay open the long image in one `ScreenshotPanel` with a scroll view. See [features/screenshot.md](features/screenshot.md).
- **A screen recording** borrows the screenshot overlay to pick an area or a window, then shows a click-through border and a bar, both `LiveCapturePanel`s that never take key, so typing still reaches the recorded app. `ScreenRecordingCoordinator`, owned by `AppCore`, owns at most one `ScreenRecordingController`. See [features/screen-recording.md](features/screen-recording.md).
- **Draw on Screen** covers each display with a transparent `LiveCapturePanel` canvas at `.screenshot` that takes key without activating Nanocast, plus a bar one level higher. `ScreenDrawCoordinator`, owned by `AppCore`, owns at most one `ScreenDrawController`. See [features/screen-draw.md](features/screen-draw.md).
- **HUDs** are separate, because a dialog asks and a HUD reports: `MessageHUDController` (the pill) and
  `VolumeHUDController` (the level box), both over a shared `HUDPresenter` that owns the
  one-at-a-time, auto-dismiss and fade policy. See [ui.md](ui.md#dialogs--hud).

`NSAlert` is never used, and that is load-bearing. Appearance is a setting: `AppCore.applyAppearance()`
assigns `NSApp.appearance` from `AppSettings.appearance`, and `.system` assigns `nil` so AppKit follows
macOS by itself. Nothing else in the app sets an appearance. Animations take the same shape:
`AppCore.applyMotion()` projects `AppSettings.animationsEnabled` into `Motion.isEnabled` and re-points
every live `AnimatedPanel` (see [ui.md](ui.md#non-negotiable-invariants)), and `AppCore.applyIconStyle()`
projects `AppSettings.iconStyle` into `IconCache.style` (see [ui.md](ui.md#icon-pack)).

## Processes

Nanocast is the main app and the processes it starts, and each of those links to the main app alone.

| Process               | Runs                                                              | Lives                                  |
| --------------------- | ----------------------------------------------------------------- | -------------------------------------- |
| Main app              | every engine and every long-lived store                           | launch to quit                         |
| Settings              | this executable again, `--role=settings`                          | while its window is open               |
| `ClipboardTextHelper` | text recognition and the thumbnail for one clipboard item         | one item                               |
| `FileIndexHelper`     | the File Search crawl                                             | one crawl                              |

Three rules decide where new work runs:

- **A role is Nanocast.** A `ProcessRole` runs this executable, so it holds Nanocast's privacy grants,
  Keychain items, preferences and `AppPaths`, and only Nanocast's own code runs in one. Code from anyone
  else never runs as a role, so it never holds Nanocast's identity.
- **The main app is the hub.** Only it runs engines. Another process asks it for work and mirrors what it
  knows, and never talks to a third: Settings sends shortcut and backup work to the main app rather
  than running it.
- **A process lives as long as its work.** On macOS 27 a long-lived process keeps the pages its freed
  memory used, so work with a large passing peak gets a process that exits when the work ends. A headless
  Swift process also costs about 4 MB before it does anything, so always-on work joins a process that is
  already running rather than starting one of its own.

`ProcessLink.spawn` starts any executable with a typed link on its stdin and stdout, and
`App/ProcessLink+Role.swift` starts this one as a role. A role speaks this build's `Codable` types, so
both ends must be one build: `Platform/Processes/LaunchedExecutable.swift` pins the executable's file identity at
launch, and a role never starts once an update or a rebuild has replaced it; Settings then offers a
relaunch.

## The Settings process

Opening Settings starts a second instance of this same executable, `--role=settings`
(`App/ProcessRole.swift`), and closing the window ends it. Process lists show it as Nanocast (Settings)
for as long as the window is open; LaunchServices has no public way to name one process apart from its
bundle, so `Platform/Processes/ProcessDisplayName.swift` sets that name through its SPI, and a macOS without it
keeps plain Nanocast. On macOS 27, malloc keeps freed small blocks dirty, so a view tree
torn down in the main app would never return its pages; a process that exits returns all of them. The
same binary means one identity: preferences, Keychain items, privacy grants and `AppPaths` are shared,
and nothing is copied.

- **Lifecycle.** `SettingsCoordinator` keeps its API. In the main app it fronts a
  `SettingsProcessController`, which spawns the child with `ProcessLink.spawn` (stdin and stdout pipes,
  `Platform/Processes/ProcessLink.swift`, framed by `Sources/ProcessIO/PipeFraming.swift`) and serves it. In the child it
  fronts the `SettingsWindowController`. The child's `SettingsApp` carries the menus, sets `.regular`
  before any window exists, and ends on the window's close or on the main app's end of stream. On
  close, Settings sends pending edits and waits asynchronously for the main app to acknowledge them.
  It exits after one second if the peer stalls. The main app reopens Settings when an outstanding
  show request reaches a closing process.
- **Focus.** macOS lets only the app the user just addressed bring another forward, so the child asks
  (`.activate`) once its window is up and the main app calls `activate(from:)`.
- **State.** The main app owns shortcut writes, deletion of launcher items and their cross-store
  references, and backup work. Settings asks for those changes and reads the resulting state through
  the mirror. The live clipboard database opens only in the main app. For other preferences,
  `App/SharedStateMirror.swift` sends
  Settings' pending defaults edits to the main app, which orders them with its own edits and
  acknowledges the resulting values. Dictionary edits merge by entry. Scalar values and encoded
  collections are atomic. Settings reapplies later unacknowledged edits when a value arrives, so a
  pane keeps the user's latest input while the main app catches up. Each process writes the
  resulting values into its defaults before its stores reload, since cfprefsd delivers writes late.
  The login item and the learning stores (ranking,
  frequent emoji, calculator history) are domains, re-read whole; the ranking's write settles before the
  peer is told. A store a pane writes outside defaults must be a `SharedDomain`, or the main app writes
  its stale copy back; `AppCore` binds every case in a switch, so a new one fails to build until both
  roles can re-read it.
  Every `reload()` assigns only what differs, so side effects still run from the main app's `track` sinks,
  and `AppSettings.reload()` switches over every `AppSettingsKey`, so a new key fails to build until it
  is adopted.
- **Work only the main app can do** goes as a `SettingsAction`: the palette editors, rooms, running a
  layout, the file index, the settings file, updates and onboarding. Backup operations use the same
  request and reply lifecycle. Losing the connection finishes all pending requests. What only the main app
  knows comes back as `MainAppStatus`, rebuilt under observation and sent when it changes. Panes reach
  both through `MainAppLink` in the environment.
- **Shortcut recording** pauses the main app's engines through `HotKeyManager.isRecordingInSettings`; the
  child's own `HotKeyManager` is loaded but never activated, so it registers nothing.

## Observation

59 types are `@MainActor @Observable`. Nothing uses `ObservableObject` or `@Published`, and views read
state through `@Environment` rather than `@EnvironmentObject`.

Three things about this model are easy to get wrong:

- **`@ObservationIgnored` on memo caches** and lazily-built collaborators. Without it, reading a memo
  registers a dependency and the view re-renders on its own cache fill. `AppCore`'s coordinators are all
  `@ObservationIgnored private(set) lazy` for this reason.
- **Never annotate `@Environment` with a type** for an `@Observable` value. The macro resolves the
  keyless overload by type, and an explicit annotation changes which overload is chosen.
- **The compiler cannot see a missed injection site.** A view reading `@Environment(AppSettings.self)`
  from a hierarchy nobody injected into compiles fine and traps at runtime, so check the injection when
  adding a hosting view.

`AppCore.track` is the pattern for reacting to a settings change outside a view. It calls `observeChanges(of:onChange:)`, which wraps `withContinuousObservation` and keeps the returned token in `AppCore`, so the observation ends with its owner. `withContinuousObservation` delivers its first event one main-actor turn late. `observeChanges` therefore compares that first read against the value read at registration, so a change made in the same turn is not lost.

## Concurrency

The target builds in **Swift 6 language mode**, so data-race violations are hard errors. Almost everything is `@MainActor`; cross-actor model types are `Sendable`. `SWIFT_APPROACHABLE_CONCURRENCY` is on, so a `nonisolated` async function runs on its caller's actor. Heavy and IO-bound work, such as the app scan, image decode, the settings-pane scan, shell execution and the FX rate fetch, is pushed off-main by `@concurrent` functions or `Task.detached`. There is exactly one actor, deliberately.

House idioms for the sharp edges:

- Block-observer lifetimes go through the RAII `NotificationToken` (`Platform/NotificationToken.swift`)
  rather than removal in a `deinit`.
- `ClipboardStore` uses `isolated deinit` for its SQLite teardown.
- Raw Carbon and C pointers are decoded to plain values before crossing into actor code (see
  `hotKeyCarbonEventHandler`).
- `HealthTicker` (`Platform/HealthTicker.swift`) runs every health check when macOS reports a
  permission or event-tap change, so the event taps do not each poll. Only a subscriber with no such
  signal passes `polling: true` and gets its one-second timer.

## The tree

Start with the feature in `Nanocast/Features/`. Small features such as Calculator stay flat.
Layouts and rooms each keep their own models and UI together.

```
Nanocast/
  App/              @main, AppDelegate, AppCore (the composition root), ProcessRole, SettingsApp,
                    SharedStateMirror
  DesignSystem/     Theme (the token source), KeyCapChip, Tooltip, SymbolImage,
                    GlassEffectView, PopoverMenu, SettingsComponents, Scrolling/, Interaction/
  Platform/         system shims and shared utilities, including Files/, Images/, Input/,
                    Localization/, Permissions/, Processes/ and Compression/
  Palette/          the palette shell: PalettePanel, PaletteWindowController, RootPaletteView,
                    the PaletteScreen protocol, PaletteCoordinator, PaletteState, PaletteMode
  Windows/          the non-palette AppKit surfaces: AppWindowController, Dialog/, HUD/, About/
  nanocast.icon/    the app icon
  Assets.xcassets/  bundled image sets
  Features/
    Calculator/     palette, history, preferences and exchange-rate fetching
    Clipboard/      Model/, Service/, UI/ and Settings/
    WindowManagement/
                    shared placement and window access, Layouts/ and Rooms/
    …               one directory per feature
    Settings/       the Settings shell only: SettingsCoordinator, its window and process controllers,
                    the main app link, the root/sidebar/detail views, the chrome,
                    navigation types, SettingsTab, AppSettings, AppSettingsKey, the settings file
                    (Model/, Service/, SettingsFileSchema), and Panes/ for cross-feature settings
Helpers/            ClipboardTextHelper/ and FileIndexHelper/
Sources/            FileIndexing/ and ProcessIO/
Packages/
  CalculatorEngine/ Package.swift, Sources/CalculatorEngine/, Tests/CalculatorEngineTests/
Tests/
  NanocastTests/
    Features/       one folder per feature, with subfolders for larger areas
    App/            app composition and shared state
    DesignSystem/   shared controls, appearance and keyboard focus
    Palette/        palette shell, selection and navigation
    Platform/       system services and helpers
    Support/        shared test utilities
    Fixtures/       bundled test inputs
  NanocastEndToEndTests/
    Calculator/     history deletion, cancellation and persistence
    Clipboard/      new copies, filtering, pinning and clearing
    CustomCommands/ argument entry, confirmation, execution and output
    Dictionary/     local lookups and keyboard navigation
    Emoji/          search, pinning and skin tone rendering
    Notes/          empty state, editing, formatting, switching and cancelling Trash
    Onboarding/     first-run navigation, completion and relaunch
    Palette/        selection, visibility, favorites, menus, Escape and Pop to Root Search
    Settings/       the Settings process lifetime and feature switches across relaunch
    Support/        isolated launches, keyboard actions and Xcode test selection
Scripts/            data generation, packaging, linting and formatting
```

Each helper has its own executable target. A new file under `Helpers/FileIndexHelper/`, for example,
goes into the file index helper alone. Put code shared by the app and helper in the relevant library.

Every `SettingsTab` maps to one `…SettingsView`, and each is a stock `Form` with
`.formStyle(.grouped)` (see [ui.md](ui.md#settings)). A pane lives with its feature; only a pane no
feature owns (General, Permissions) lives in `Settings/Panes/`. So does a pane that several features share: Navigation, and Screen, which composes the screenshot and recording sections. The four launcher-category panes
(Applications, System Settings, System Actions, Commands) are thin wrappers over the shared
`LauncherItemsSection`.

`SettingsTab` and `SettingsSection` both identify by the case itself, never by an index. A selectable
`List` flattens section and row IDs into one namespace, so overlapping `Int` IDs make SwiftUI drop
whole sidebar groups; `SettingsHistoryTests` pins the two namespaces apart.

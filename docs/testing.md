# Testing and verification

The shared Xcode scheme and the root Swift package each run the app's and the local package's
Swift Testing suites together. The [end-to-end UI tests](#end-to-end-ui-tests) run separately
because they take focus on the desktop. The manual sweep at the bottom of this file covers the rest.

## Definition of done

Run the applicable checks locally on the final inputs. Fix any docs the change made inaccurate in
the same commit. Choose manual checks from the sweep below based on the behavior you touched.

| Change                                  | Local checks                                                                              |
| --------------------------------------- | ----------------------------------------------------------------------------------------- |
| App, package, tests or build inputs     | [Full suite](#the-test-suite) with **no new Debug warnings** and [lint](#lint)            |
| Documentation or agent instructions only | Check changed links, commands and `git diff --check`                                     |
| Tooling only                            | Exercise the changed tool and its failure paths. Check the app too if its inputs changed. |

For app work, use focused tests during iteration when they help. Run the full suite once when the
edits settle. The test action builds the Debug app. Lint includes purity, test structure and
settings search.

Reuse passing results across follow-ups and commits when the files and environment each check used
are unchanged. Include uncommitted files, generated resources, fixtures, dependencies and build
settings in that comparison. If unsure, rerun the affected check. Report what ran and what was reused.

There is no CI: every check is on you, run locally.

## The test suite

The `Nanocast` Xcode scheme runs `NanocastTests` and `CalculatorEngineTests` with one worker.

```sh
xcodebuild test -project Nanocast.xcodeproj -scheme Nanocast -destination "platform=macOS,arch=$(uname -m)" \
    -derivedDataPath build/DerivedData -parallel-testing-enabled NO -quiet
```

For a focused run, append `-only-testing:NanocastTests/PaletteSuite` or
`-only-testing:CalculatorEngineTests/ArithmeticTests`.

VS Code's **Run All Tests** uses Swift Testing's default parallelism. To run the same suites
from the repository root, use

```sh
swift test
```

After a successful focused `xcodebuild test` or `build-for-testing`, use the Xcode command above with
`test-without-building` in place of `test` and omit `-only-testing`. This requires unchanged app and
test inputs, scheme, destination, toolchain, flags and DerivedData. After any build input changes, use
`test` so Xcode updates the products. A focused pass alone never covers the full suite.

Run one heavy command at a time. Retry a failed test in isolation with `test-without-building` on
the same products and report both outcomes.

`-quiet` leaves the build's errors and each failed check with its values. Xcode's test navigator
and [VS Code's Testing view](development.md#tests-in-the-editor) can run a single test.

In Xcode, `Nanocast Dev.app` hosts `NanocastTests`. The SwiftPM runner used by VS Code loads the
same tests without launching the app. Both use `@testable import Nanocast`. Use `Bundle.nanocast`
for app resources and `Fixture.url` for files in the test bundle. The hosted test target includes
the clipboard extractor from the helper folder. SwiftPM tests import the helper targets directly.
The signed app keeps Vision in the helper process.
When hosting `NanocastTests`, `NanocastLaunch` sees the test session and runs a
bare `NSApplication`, so no hotkey, menu-bar item, monitor or preference load runs underneath a suite.

The shared `Nanocast` scheme uses one test runner for `NanocastTests`. Keep each test's scratch
state [isolated](#isolation) so tests can also run safely in parallel. Use `.serialized` only when
tests in a suite share an exclusive resource, such as `IconCache`'s process-wide caches. Add a
one-line comment naming that resource.

Suites test the **shipped sources**, never a copy. The pure layer's boundary is held by
`./Scripts/lint.sh`, which fails when a `Model/` file or a package source imports AppKit, SwiftUI or
Cocoa, and by the injected environment: a `Model/` type handed its clock, filesystem and rates is one
a suite can test deterministically. A `Model/` type a suite cannot build without the running app is
the signal that an effect leaked into a decision.

### End-to-end UI tests

Use an unlocked macOS session. Xcode may request permission to automate the desktop on the first run.

- In VS Code, expand **NanocastEndToEndTests → DesktopTests**. Select a feature or a test.
- In Terminal, start each SwiftPM filter with `NanocastEndToEndTests`, as in the example below.
- In Xcode, choose the **NanocastEndToEnd** scheme and press ⌘U.

The default SwiftPM run and VS Code's **Run All Tests** mark UI tests as skipped. Selecting
the UI target on its own runs each selected case through Xcode and checks that its result bundle
contains the requested test and layout.
Use the scheme directly for the whole suite so Xcode can build and launch the runner once.

```sh
swift test --filter 'NanocastEndToEndTests.*escapeClearsSearchBeforeClosing'

xcodebuild test -project Nanocast.xcodeproj -scheme NanocastEndToEnd -destination "platform=macOS,arch=$(uname -m)" \
    -derivedDataPath build/DerivedData -parallel-testing-enabled NO -quiet
```

Xcode 27.0 (27A266a) aliases `Testing` to `_Testing_Unavailable` in UI test bundles, so the
`NanocastEndToEnd` scheme does not build with it. Use a later Xcode 27 release for these tests.

The `EndToEnd` configuration builds the same app target with Debug behavior and a dedicated
`com.nanocast.app.dev.e2e` identifier. Swift Testing drives the app through XCUIAutomation. Each
case gets a temporary home with a fresh exchange rate cache. Relaunches within a case reuse that
home. The runner terminates the test app and restores the previous app after each case.

Onboarding starts at Welcome. Shared palette flows run in **both compact and expanded mode**.
The compact shortcut test runs only in compact mode. The tests cover keyboard focus, mouse clicks,
menus, argument entry and Pop to Root Search. Relaunch checks cover onboarding, favorites, search
visibility, calculation history, emoji pins and Notes.

- macOS can retain preferences across temporary homes. The runner clears the dedicated E2E
  defaults domain before and after each case while the app is stopped. Its shared-preference
  entitlement names only that domain. Leave a preference out of the launch arguments when
  testing that it survives `relaunch()`.
- The Settings tests check the child process lifetime and change Emoji through the temporary
  home's `settings.json`. Verify the controls inside the Settings window in the manual sweep.
- The custom command prints its arguments and appends them to a file in the temporary home.
- The emoji test checks the selected tone without pasting. Notes cancels Move to Trash. The store
  tests cover actual removal with an injected Trash folder.
- Define Word uses the Mac's enabled dictionaries.

Command-Escape needs Accessibility access for **Nanocast Dev E2E**. On a Mac already set up
for that check, prefix the Xcode command with `TEST_RUNNER_NANOCAST_TEST_COMMAND_ESCAPE=1`
or the SwiftPM command with `NANOCAST_TEST_COMMAND_ESCAPE=1` and select the command-Escape test.
Keep the [physical keyboard check](#manual-regression-sweep) for the system-reserved chord.

The Clipboard History test starts with two rows in the test app's own database. Live capture is
opt-in and requires an empty Mac clipboard. Prefix the Xcode command with
`TEST_RUNNER_NANOCAST_TEST_CLIPBOARD=1` or the SwiftPM command with `NANOCAST_TEST_CLIPBOARD=1`.
This case puts a unique sample on the Mac's clipboard. Other clipboard managers can record it.
The runner removes its sample after the check and leaves any newer copy alone.

Add suites in `Tests/NanocastEndToEndTests/<Feature>/` as nested types in `extension DesktopTests`.
The parent suite serializes keyboard use and gates desktop access. Follow
[`PaletteTests`](../Tests/NanocastEndToEndTests/Palette/PaletteTests.swift) and use
`@Test(arguments: Launch.palettes)` with `EndToEnd.run`. Wait for the relevant control or
value before the next action. The delayed reset test waits through the shortest real timeout
because reopening sooner cancels the reset.

### Writing a suite

```swift
import Foundation
import Testing

@testable import CalculatorEngine

@Suite("Arithmetic")
struct ArithmeticTests {
    @Test(arguments: [("2+2", "4"), ("2^3^2", "512"), ("5!", "120")])
    func display(_ query: String, _ expected: String) throws {
        let display = try #require(Self.display(of: query))
        #expect(display == expected)
    }

    @Test func tooDeepAnExpressionHasNoResult() {
        #expect(Self.display(of: String(repeating: "1+", count: 128) + "1") == nil)
    }

    private static func display(of query: String) -> String? { … }
}
```

- **Where to put a test** — Mirror the feature under `Tests/NanocastTests/Features/<Feature>/`.
  Shared areas such as `App/`, `DesignSystem/`, `Palette/` and `Platform/` sit beside `Features/`.
  Package suites stay in `Packages/<Name>/Tests/<Name>Tests/`.
- **Grouping** — A feature with multiple suites has a parent such as `ClipboardSuite`.
  Declare `ClipboardSearchTests` inside `extension ClipboardSuite` and give it `@Suite("Search")`.
  The navigator shows **Clipboard → Search**. A feature with one suite can use its own name directly.
  Keep the type and file names aligned. Split a long suite into `<Suite>+<Topic>.swift` files.
- **Shared inputs** — Put helpers in `Support/` and bundled files in `Fixtures/`.
  Use `Fixture.url("Platform/process-link-peer.js")` to locate a bundled file. Xcode and SwiftPM
  discover new test files automatically.
- **Shape** — Put `@Test` functions in a struct. Use `@MainActor` when the subject requires it.
  Per-test setup goes in `init`. Use a `final class` with a `deinit` for cleanup or hold a
  helper from `Support/` that cleans up after itself.
- **Names.** A test's name says the behaviour it pins: `tooDeepAnExpressionHasNoResult`. Add a
  display string only when a name cannot carry it.
- **Tables.** A list of cases is `@Test(arguments:)`, one argument per case, so a failure names its
  input. Two parallel lists go through `zip`.
- **Checks.** `#expect` for every check; `#require` where the rest of the test cannot run without it,
  such as unwrapping. `#expect(throws:)` for errors.
- **Waiting.** An `async` test awaits its subject. A callback is awaited with `confirmation`, and a
  state change on an `@Observable` subject with `for await … in Observations { … }` under a
  `.timeLimit`. A bounded wait is for a subject that itself has a deadline; never `sleep` until
  something is probably done. A fake standing in for a blocking system call may hold its caller's
  thread on a `Pipe` read the test writes to, as `CommandEscapeTapTests`' `Gate` does; the test awaits.
- **Traits, not code paths.** An environment gate is `.enabled(if:)` and a hang guard `.timeLimit`.
  A test body never reads `ProcessInfo` to decide whether to run. Fix or delete a failing test; one that
  must wait is `.disabled("reason")` or `withKnownIssue("reason")`, with `.bug` where one is filed.
- **Crashes.** Code meant to stop the process is an exit test, `#expect(processExitsWith:)`.

#### What a suite never does

A suite is written for Swift Testing, never as a script of checks that a `main()` runs in order.

- **One test per behaviour.** Each test must work independently, in any order and under parallel
  execution. Never one `@Test` that runs everything.
- **The check sits in the test.** A helper builds an input or reads a result, such as `display(of:)`
  above. One that must check takes `sourceLocation: SourceLocation = #_sourceLocation` and passes it to
  `#expect`, so a failure still points at the test's own line.
- **Helpers throw.** An error in a fixture reaches the test; `try?` with a default would hide it.
- **No mutable `static` state.** Shared, immutable fixtures are `static let`. Anything a test changes is
  its own, created in `init`; a value scoped to one test is a `@TaskLocal`.
- **No hand-rolled waiting.** A test waits with `async`/`await` or `confirmation`, never a
  semaphore, a `RunLoop` spin or a sleep.
- **`Issue.record`** only where no expression can state the check.

SwiftLint applies the same custom rules in `.swiftlint.yml` to app and package suites:

- stopping the host outside an exit test: `exit`, `fatalError`, `precondition`, `assert` and their
  `…Failure` forms;
- shared mutable state: a stored `static var`, or a `var` at file scope, attributes such as
  `@MainActor` included, `@TaskLocal` aside;
- blocking waits: `DispatchSemaphore`, a `RunLoop` or `CFRunLoop` spin,
  `Thread.sleep`, `sleep`, `usleep`;
- shared system state: `UserDefaults.standard`, `UserDefaults()`, the general pasteboard;
- a skip without a reason: `.disabled()`, a bare `withKnownIssue`;
- `XCTest`.

A test that passed before a change passes after it. There is no "I'll fix it next commit". If a change genuinely invalidates a check, the check is rewritten in the same commit
with the reason in the message.

### Isolation

Under the default Xcode scheme, `Bundle.main` in `NanocastTests` is `Nanocast Dev.app`, with access to
the dev channel's real state. Under SwiftPM the runner supplies `Bundle.main`. Both have access to your
login session. Keep test state separate from the apps you use:

- **Preferences:** a `UserDefaults(suiteName:)` unique to the test, removed afterwards: a
  `ScratchDefaults` from `Support/`, held for as long as the test uses it. Never `UserDefaults.standard`.
- **Files:** a UUID-named directory under `temporaryDirectory`, removed afterwards: a
  `ScratchDirectory` from `Support/`, held for as long as the test uses it. Never the real `AppPaths`
  or Application Support.
- **Process environment:** never `setenv`. Suites can share a process, so a variable a test
  needs travels in what it launches. The host inherits
  `xcodebuild`'s environment, not your shell's, so it has no shell `PATH`: a `NodeScript` from
  `Support/` installs a Node stub with the shell's `node` linked beside it.
- **Peers:** a suite never relaunches the host to play the other side of a pipe. A stub script in
  `Fixtures/` stands in, as `PipeFramingTests`' `process-link-peer.js` does.
- **Keyboard focus.** Keep unit-test windows hidden. Send synthetic events directly to a private
  responder or test the routing decision. An offscreen key window can still intercept typing.
- Use `NSPasteboard.withUniqueName()` for **pasteboard** tests. Only the opt-in
  [Clipboard History UI test](#end-to-end-ui-tests) drives the Mac's clipboard.

`NotesEditorTests` exercises native editing with `writeSelection(to:types:)` and
`readSelection(from:)` on `NSPasteboard.withUniqueName()`. Native Copy and Cut write to the general
pasteboard, where a running Nanocast would record test data as a genuine copy. `PasteboardTests`
also uses a private pasteboard. `ClipboardManager.fileURLs(on:volatileRoots:)` and
`Paster.write(_:store:to:)` each take the thing they act on as a parameter: a seam that exists so the
test never has to reach for the shared board. Its scratch tree lives under `temporaryDirectory`, which
is itself a volatile root, so the cases about _reading_ files inject an empty root list and the
durability cases run against the shipped roots, with a staged file in `/private/tmp` (a
`ScratchDirectory(_:in:)`) and one in `temporaryDirectory`. File URL boards also cover the capture
cap, exact ordering, rejected prefixes, duplicates and symlinks using private fixtures. The reader cases
add the limit boundaries and the predicate call counts. `Paster.copy(_:store:to:)` and
`copyPlainText(_:to:)` take a board the same way, and `ClipboardEditRunner(pasteboard:)` passes its
own, so `ClipboardCoordinatorTests` reads Edit Entry's copy off a private board.

When a test needs to control an effect (a quit, a Trash move, a Carbon registration), the type under
test takes that effect as an injected dependency. A test never redeclares an app type to stand in for
it, and app code never branches on whether it is under test.

### What to run when

If a change touches anything in the right column, the suite on the left is mandatory.

| Suite | Guards |
| --- | --- |
| `FuzzTests` | `Launcher/Model/LauncherMatch.swift`, `LauncherOrder.swift`, `LauncherSuggestions.swift`, `EntryNaming.swift`, `ScriptRomanization.swift`, `SearchRelevance.swift`, `LauncherRankingStore.swift`: **a new ranking complaint is a new case in its `denseIndex`** |
| `FileSearchTests` | `Sources/FileIndexing/Model/`: folding, masks, scoring, ignore rules, priors, scopes |
| `HelperExecutableTests` | Both embedded helpers are executable at the URLs used by the app and the SwiftPM runner |
| `FavoritesTests` | Favorite slots, digit labels and physical key codes |
| `FileIndexTests` | `FileIndexCrawler`, `FileIndexSnapshot`, `FileIndex`: a real fixture crawled, written, mapped, searched and live-updated |
| `FileSearchSessionTests` | serialized query execution, coalescing, cancellation and refresh |
| `MenuSearchTests` | `MenuSearch/Model/` decisions, `MenuSearch/Service/` session filtering, the shared `FuzzyMatch` scorer |
| `ActionMenuSearchTests` | Action-menu query normalization and shared fuzzy matching |
| `AppInstallationTests` | Multiple app copies and app-wide preferences; file-favorite persistence, mixed ordering, hidden slots and restoration through the existing favorite key list |
| `RankingTests` | `Launcher/Model/LauncherRankingStore.swift` |
| `ScopesTests` | `Launcher/Model/SearchScopes.swift` |
| `LinkDestinationTests` | `Launcher/Model/LinkDestination.swift`: web, deeplink, network and path detection against an injected home |
| `AppNameTests` | `Platform/Localization/AppDisplayName.swift` and `Platform/BundleEnglishName.swift`: every path that names a scanned bundle |
| `CalculatorEngineTests` | Arithmetic, currencies, dates, number formats, phrases, time zones, units and wording |
| `ClipboardSearchTests` | Ordinary and OCR result ordering, opt-in lifecycle, cancellation, pins and type filters |
| `ClipboardTextTests` | Apple Vision/PDF extraction, scheduling, retry backoff and recovery |
| `PasteSequenceTests` | `Clipboard/Model/PasteSequence.swift`: the walk's order, its end, and what starts it over |
| `ClipboardTests` | `Clipboard/Model/ClipboardStore.swift`, `ClipboardFilter.swift`, `ClipboardFileKind.swift`, the colour trio |
| `ClipboardCoordinatorTests` | Edit Entry selection across query/type changes and pins, failed writes, deletion during editing and cancellation; `ClipboardEditRunner` on an isolated database and a private pasteboard |
| `ClipboardThumbnailTests` | `Platform/Images/ImageThumbnail.swift` copies against the real store: a remove or clear mid-copy leaves none, same-named JPEG/PNG copies stay apart, a timeout or cancel frees the queue, and a failed or unreadable copy falls back to the original; a stand-in script plays the helper |
| `PasteboardTests` | `Clipboard/Service/ClipboardManager.swift` capture and `Paster.write`: what a Finder copy reads as, and what a file or image entry writes back |
| `EmojiTests` | `Emoji/Model/EmojiCatalog.swift`, `EmojiGridGeometry.swift` and the generated data |
| `EmojiSearchTests` | `Emoji/Service/EmojiIndex.swift`, `FrequentEmojiStore.swift`, `Scripts/gen-emoji.js`'s keyword format |
| `CommandEscapeTapTests` | `Palette/CommandEscapeTap.swift`: worker run-loop dispatch that never waits for main, timeout recovery, stale actions, installation cancellation and teardown; an injected `Installer` hands out private ports, and no event is posted |
| `PaletteNavigationTests` | `Palette/PaletteState.swift`'s screen motions (`prepare`, `replace`, `push`, `pop`) and hover arming, pointer drift, scroll disarming and highlight tokens |
| `CompactBarTests` | Compact shortcut order, selection boundaries, zero-to-four slots, identifiers, isolated preferences and invalid settings-file rejection |
| `PaletteEscapeTests` | `Palette/PaletteEscapeAction.swift`, `CommandEscapeTap.isChord`: what each Escape press undoes, under both Escape preferences and the compact root |
| `PaletteFilterTests` | `Palette/PaletteFilterAction.swift`: which header menu ⌘P opens on each screen, collapsed or not |
| `PaletteShortcutTests` | `Palette/PaletteShortcut.swift`: every row chord, which need the expanded palette and which close an open menu |
| `PaletteTabTests` | `Palette/PaletteTabAction.swift`: the Tab ring, with the clipboard turned off, and sub-screens exiting it |
| `ASCIILayoutTests` | `Platform/Input/ASCIIKeyboardLayout.swift`: named keys keep SwiftUI's key; letters recover from an ASCII layout |
| `PaletteSelectionTests` | `Palette/PaletteState.swift` selection bounds and `Launcher/UI/LauncherScreen.swift` row order, including cards, favorites and files |
| `InterfaceSizeTests` | `DesignSystem/InterfaceMetrics.swift`, `Features/Settings/InterfaceSize.swift` |
| `AppearanceTests` | `DesignSystem/Theme.swift`'s colours, `Settings/AppAppearance.swift`, `Platform/Images/SystemIconTheme.swift` |
| `FormInputTests` | Native field/textarea sizing, editing alignment, placeholders, Tab, Unicode selection, undo and code fonts |
| `PalettePlacementTests` | `DesignSystem/Theme.swift`, `Palette/PalettePlacement.swift` |
| `ScrollRevealTests` | `DesignSystem/Scrolling/SelectionReveal.swift` |
| `KeyboardFocusTests` | `DesignSystem/Interaction/KeyboardFocus.swift` |
| `PaletteMenuClickTests` | `Palette/PalettePanel.swift`: click dismissal and forwarding of subsequent presses, scroll dismissal on native forms and header-field boundary arrows |
| `PaletteSearchFieldTests` | `Palette/PaletteSearchField.swift` covers query alignment at each interface size, focus changes, screen prompts and accessibility labels, horizontal scrolling, line break cleanup, clearing and editor bounds for search, inline arguments and menu search. |
| `HyperKeyEngineTests` | Hyper chord transitions for every physical key, device-bit holds, own-bit and other-Shift residue, released modifiers, the Quick Press rule, repeats and interruption recovery |
| `HotKeyTests` | `HotKeys/Model/DoubleTapModifier.swift`, `DoubleTapDetector.swift`, `ModifierKey.swift`, `ModifierKeyDetector.swift`, `HotKeyBinding.swift`, `HotKeySpelling.swift`, `HyperKey.swift`, `HIDKeyMapping.swift`, `HotKeyAction.swift`, `Service/KeyShortcut.swift`, and the command→action mapping in `Launcher/Model/CommandID.swift` |
| `HyperKeyTests` | `HotKeys/Model/HIDKeyMapping.swift`, `HyperKeyConflictPolicy.swift`, `Service/KeyboardRemapper.swift`, `RemapInstanceLock.swift`: mapping ownership, refused writes, crash recovery, device reconnection, conflict severities, Modifier Keys and Karabiner parsing, another app taking over Caps Lock, one process per Hyper Key; fake keyboards behind `KeyboardMappingSystem` |
| `HotKeyDispatchTests` | `HotKeys/Service/HotKeyManager.swift`, `ModifierTapMonitor.swift`. Secure Input side isolation, shared Control registrations, press and release routing, action allowance, binding reload, Settings recording and onboarding conflicts. Uses scratch preferences, fake Carbon registrations and a private Mach port. |
| `PipeFramingTests` | `Sources/ProcessIO/PipeFraming.swift`, `Platform/Processes/ProcessLink.swift`, `LaunchedExecutable.swift`: a frame round-trips, both size bounds hold, a clean end of stream reads nil, a link to a Node peer (`Fixtures/Platform/process-link-peer.js`) delivers large frames in order and closes once, an oversized message to a stalled peer closes it, and an executable rewritten or swapped is replaced |
| `SharedStateMirrorTests` | `App/SharedStateMirror.swift`: Settings' defaults edits keep pending input, merge dictionary entries, converge in the main app's order and never echo |
| `DictionaryTests` | `Dictionary/Model/DictionaryEntry.swift`, `DictionaryMarkup.swift`: a real XHTML record and the plain-text fallback, read into page blocks |
| `CalloutTests` | `DesignSystem/Theme.swift`, `HotKeys/UI/CalloutPlacement.swift` |
| `SystemActionTests` | `SystemActions/Model/SystemAction.swift` |
| `MicrophoneMuteTests` | Native input mute, delayed confirmation, device switches and failures; `SystemActionRunner.AudioProperties` stands in for CoreAudio |
| `VolumeTests` | `SystemActions/Model/VolumeLevel.swift` |
| `WindowCommandTests` | `WindowManagement/Model/WindowCommand.swift`, `WindowPlacementEngine.swift`, `WindowActionMemory.swift` |
| `WindowPresetTests` | `WindowManagement/Model/WindowShortcutPreset.swift`: the preset tables, the apply plan and `matching` |
| `SpaceGestureTests` | `WindowManagement/Model/SpaceGesture.swift`: the Dock-swipe field tables, the 16.16 encoding and the payload bytes |
| `WindowLayoutTests` | `WindowManagement/Layouts/Model/` and `WindowManagement/Model/CustomWindowSize*.swift`: the layout record, its geometry and its inverse, the plan and the store, reloads included; custom sizes' units, frames and store |
| `WindowRoomTests` | `WindowManagement/Rooms/Model/`: every room layout and its minimum sizes, the grid, arrangement reading, window matching, parking, the plan, Tab's choices, going back and the three stores |
| `WindowSwitchTests` | `WindowSwitcher/Model/`: tile labels, recency order, the first selection, the trigger chord, the grid and the on-screen windows the sweep missed |
| `CustomCommandTests` | Command storage and execution, a reload of another writer's library, editor drafts, argument identities and dynamic keyboard focus |
| `CustomCommandListTests` | Browser result snapshots, observation, row actions and empty-library messages, over a recording `CustomCommandHandling` |
| `UninstallTests` | all five pure files in `Uninstall/Model/` |
| `UninstallCoordinatorTests` | Confirmation, the exact installation quit gate, success and refusal feedback, and busy-state release through recorded effects |
| `NotesTests` | all of `Notes/Model/` and `Notes/Service/`, including the Markdown parser, edit plans and reveal policy, plus the real fuzzy matcher and signposts |
| `NotesEditorTests` | the Notes editor, rendered and literal, with real TextKit 2 and AppKit editing objects: styling, reveal, layout fragments, keys, chords, clicks beside hidden syntax, checkboxes and links |
| `RaycastTests` | `Backup/Service/RaycastDecoder.swift`, `Scrypt.swift`, `Platform/Compression/Zlib.swift`, `Clipboard/Model/RaycastClipboardImport.swift` and import-time clipboard retention |
| `IconCacheTests` | `Platform/Images/IconCache.swift`: row sizing at 1×/2×, warm reuse, stamp and style invalidation, bitmap release, fitted geometry across all 256 alpha values, and that a row icon draws identically to the 96px one |
| `EntryIconTests` | `EntryIcon`: that each case draws, caches and prints apart from the others, and that a moved `FileIconStamp` retires the bitmap decoded before it |
| `QuickLookPolicyTests` | `Platform/Files/QuickLookPolicy.swift`: the types the system previews, the ones it draws as an icon, and a folder named like a file |
| `ScreenshotSelectionTests` | all of `Screenshot/Model/`: pixel rects, handles, draw, move, resize, keyboard nudge, window snap and the window shot crop, chrome placement, file names and the sRGB hex |
| `ScreenshotAnnotationTests` | all of `Screenshot/Model/`: tool keys, Shift constraints, the arrow outline, hit testing, drawing, moving, restyling, deleting, undo and redo, text edits, steps, the highlighter and mosaic order |
| `ScreenDrawTests` | `Screenshot/Model/` plus `ScreenDraw/Model/`: tool and ink keys, a stroke that starts on a mark, lines and arrows, typing and editing a text, the eraser across several strokes, clear, and their undo steps |
| `ScreenshotStitchTests` | `Screenshot/Model/` plus `ScrollFrame` and `ScrollStitchFile`: slices a page with a sticky header, a sticky footer, blank runs and a moving scrollbar into frames, then requires a rebuild within one level through the stitch and through the file, with noise on every pixel, a repeating list, a blank overlap, a hover highlight, a lost frame and the height cap |
| `ScreenRecordingQualityTests` | `ScreenRecordingQuality` sizes: each quality fits its frame, keeps even sizes and never scales up |
| `ScreenRecordingTests` | `ScreenRecordingFormat`, `ScreenRecordingOptions`, `ScreenRecordingRunner` and `RecordingJoinService` against the live ScreenCaptureKit — records a small area of the main display, then requires that a stop at any moment from 0 to 300 ms after the start (every 2 ms from 30 to 60 ms), or from the start callback, ends the recording and leaves a playable file or none, that two segments with a pause between them join into one movie as long as both parts, that a stop which drops its last 0.4 s keeps the rest and that a part cut at 0.3 s joins as 0.3 s, that system audio adds exactly one audio track, that a window of the recording process shows in the file only when the runner names it, and that a window recorded in place keeps the named window and leaves out a window above it. It skips the live part when the test host has no Screen Recording grant, or when no display can be captured, for example while the screen is locked |
| `ScreenshotRenderTests` | `Screenshot/Model/` plus the painter, text, mosaic and renderer services — probes the pixels of rendered fixtures: plain crops, marks in place, window shots with transparent corners, the highlighter's half-transparent ink, steps, mosaic blocks and blur, and text |
| `SettingsBackupTests` | `Settings/AppSettingsKey.swift`, `Backup/Model/SettingsBackupCoverage.swift` |
| `SettingsFileTests` | Settings keys and value tokens, JSON round trips and issues, import and replace, debounced saves and flush, real file monitoring and symlinks, and per-channel paths on scratch storage |
| `LauncherFileTests` | Launcher settings records, ordering, omitted fields and validation of hand edits |
| `WindowFileTests` | `WindowManagement/Model/WindowManagementFileFormat.swift`: command shortcuts, custom sizes, layouts and rooms as settings.json spells them, hand edits and bad records |
| `LauncherSettingsFileTests` | Launcher settings application: invalid records, partial edits, deferred bundles, shortcut moves and records outside search scopes; isolated preferences, injected installed entries and a `HotKeyManager` never activated |
| `BackupArchiveTests` | all of `Backup/Model/`, plus `Backup/Service/BackupStaging.swift`: the bundle, the archive, and every `SettingsBackup` field in exactly one slice that a crafted file cannot widen |
| `SettingsHistoryTests` | Settings Back and Forward, sidebar and search identities, result ranking, section reveal requests and highlights |
| `UpdatesTests` | `Updates/Model/`: version precedence, install route, readiness |
| `UpdateCheckTests` | Update pump startup and request cancellation, cache freshness and offer suppression on restart, independent manual checks and one-shot install reports |

### Purity checks

The `model_purity` rule in `.swiftlint.yml` rejects AppKit, SwiftUI and Cocoa imports in package
sources, every feature's `Model/` directories (including nested ones) and the pure files in flat
features. Keep those files covered when moving them.

Beyond the imports, the injected-environment half is not mechanically checkable, so it is worth an eye
when touching a pure file:

- `CalculatorEngine` still takes its clock via `now`/`calendar`, its rates via `rates` and its
  separators via `format`
- `Uninstall/Model/`'s deciding half still receives directory **names** and a `PathFacts`, never URLs
- `HotKeys/Model/DoubleTap*` still take the clock as a parameter
- Window Management models still touch no `NSScreen` and make no AX calls, including rooms and layouts
- `Launcher/Model/LinkDestination.swift` is still handed the home directory rather than reading it
- `Sources/FileIndexing/Model/` is still handed the home directory rather than reading it

## Build and size checks

Keep `build/DerivedData` for the normal signed Debug build and tests. Use a separate DerivedData
directory for experimental flags such as `-vfsoverlay`. Run a separate build only when checking
a distinct configuration, such as unsigned Debug or Release for a size comparison.

```sh
xcodebuild build -project Nanocast.xcodeproj -scheme Nanocast -configuration Debug \
  -derivedDataPath build/unsigned CODE_SIGNING_ALLOWED=NO
xcodebuild build -project Nanocast.xcodeproj -scheme Nanocast -configuration Release \
  CODE_SIGNING_ALLOWED=NO
find ~/Library/Developer/Xcode/DerivedData -name "Nanocast*.app" -maxdepth 6 -print -quit
```

- Zero **new** warnings. Pre-existing ones are not your problem; new ones are.
- No `@unchecked Sendable`, `nonisolated(unsafe)` or `assumeIsolated` added without a stated reason.
- The type-checker did not time out. `LauncherList.rows` already carries an explicit annotation for
  this reason; the fix for a timeout is an annotation, not a restructure.
- Release binary growth under **2%** for an ordinary change.

### Lint

```sh
./Scripts/lint.sh
```

`lint.sh` runs SwiftLint with `--strict`, so every violation blocks, and then `./Scripts/format.sh --check`. The rule decisions and the formatter configuration are in [development.md](development.md#linting). No tool checks the comment policy in [standards.md](standards.md#comments).

SwiftLint checks [model and package imports](#purity-checks) and flags tests that touch shared
state, block or stop the host ([What a suite never does](#what-a-suite-never-does)).
Where a rule is wrong, switch it off for that line and say why:
`// swiftlint:disable:next <rule> - <reason>`. A disable left open for the rest of a file is an error.

The script then runs `Scripts/check-settings-search.js`, one check SwiftLint can't: every
`SettingsAnchor` must be claimed by a section, and every row in `SettingsSearchCatalog` must be
marked by a `SettingsRowTitle`. Either gap compiles and reads fine, and fails only at runtime as a
search result that navigates and then sits there.

## Performance measurement

`Platform/Signposts.swift` emits eight intervals on the `com.nanocast.perf` subsystem: `AppCore.start`,
`AppIndex.scan`, `AppIndex.rank`, `PaletteWindowController.show`, `UninstallScanner.discover`,
`UninstallScanner.measure`, `Notes.search` and `FileIndexer.update`. Open the Time Profiler or
`os_signpost` instrument in Instruments and filter to that subsystem; nothing needs recompiling.

There are no benchmark tools in the repository. Measure a change with Instruments and these signposts,
on the build that ships it.

`Signposts.interval` owns an explicit `defer` around the wrapped work on purpose. The obvious spelling
leaks the interval when the work throws, because the `.end` emit is skipped on the throw path and the
instrument then shows an interval that never closes.

Measure before optimising, and measure the same way twice. For cold launch: quit fully, relaunch, time
it three times, take the median.

### Recorded baselines

Measured at the end of the 2026 refactor, on `main`; the binary, launch, summon, footprint and search
rows in the December 2026 perf pass. Useful as orders of magnitude, not as contracts.

|                                           | Value                                                                                                                                                                |
| ----------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Release binary                            | 9,239,424 B at `-Osize` (10,420,456 B at `-O` on the same commit)                                                                                                    |
| Launch, user launch                       | `AppCore.start` begins at 114 ms, first palette show 58 ms, first app scan done at 258 ms (median of 5)                                                              |
| Palette summon, warm                      | ~9 ms in `PaletteWindowController.show`                                                                                                                              |
| Footprint after launch                    | 32 MB at 6 s                                                                                                                                                         |
| Emoji search, typing                      | 0.48 ms p50 per keystroke                                                                                                                                            |
| Menu search, 2,000 items                  | 4.0 ms p50 per keystroke                                                                                                                                             |
| Resident memory                           | 40–80 MB in normal use; the hard ceiling is 100 MB                                                                                                                   |
| `SettingsPaneScanner` warm scan           | 0.014 ms (16.5 ms cold), 52 panes                                                                                                                                    |
| Largest view / owner                      | `RootPaletteView` 662 lines, `AppCore` 284 lines                                                                                                                     |
| Comment density                           | 1,653 of 27,289 source lines (6.1%)                                                                                                                                  |
| The old harness suite                     | ~15 s wall clock, 11-way parallel (~98 s serial, ~140 s before either)                                                                                    |
| `ClipboardStore.pinnedItems`              | 27–127 µs per uncached search, 1,000-row window; no cache earns its invalidation yet                                                                      |
| Rendered Notes editor, 100,000 characters | 30 ms install and full restyle; 7.5, 5.9 and 3.3 ms per character typed at the end, middle and start (5.2, 3.1 and 0.6 ms with rendering off); 0.6 ms per caret move |
| `count items of trash`                    | 5,000 ms against a cold Finder on an _empty_ Trash, 110 ms warm — why AppleScript is detached                                                                        |

Launch and summon rows come from a Release build under the Dev bundle ID
(`NANOCAST_BUNDLE_IDENTIFIER=com.nanocast.app.dev CODE_SIGN_IDENTITY=-`) and the signposts: run its
binary directly for a user launch, then `open` the running app to summon the palette again.
Allocation counts have never been captured.

## Manual regression sweep

Run the core sweep for any change that touches the palette. Run the scoped section for each
feature you touched. Budget about five minutes plus three per section.

Run against the **Debug channel** (`Nanocast Dev.app`, `com.nanocast.app.dev`). It has its own prefs,
caches, TCC grants and login item, so this cannot disturb an installed copy.

### Core

- Palette hotkey opens the launcher; pressing it again closes it; Escape clears a non-empty query,
  then hides on a second press; clicking away closes it
- Search a mode command (Clipboard History, Search Emoji, Search Files, Search Custom Commands)
  and run it: Escape returns to the launcher **with the query still typed and the row still
  selected**, and the next press clears it. On the same screen opened from its own global hotkey,
  Escape with an empty query hides the palette
- ⌘esc from any depth lands on an empty root search with the window still open — **must be checked
  on a real keyboard**: macOS claims the chord, so `CommandEscapeTap` is the only thing that
  delivers it and it needs Accessibility granted to the running build. With the palette closed, ⌘esc
  still does whatever macOS does with it. Open a menu or dialog over the palette and verify ⌘esc
  passes through while the palette is not key; after dismissing it, the palette chord works again
- A bare ⌫ in an empty field walks the same path Escape does
- General ▸ Escape Key Behavior set to `Close window and pop to root`: Escape on sub-screens closes
  the window, and reopening lands on the root search whatever Pop to Root Search says
- Reopening focuses the search field with an empty query, in the same position and at the same size
- Type in Search, Tab into a custom command argument, then return to Search. The query stays
  level throughout. Open Custom Commands and Calculator History and check the first typed letter
  against each prompt
- Move the pointer slowly from search, arguments, menu search and form fields into the surrounding
  space. The I-beam should return to an arrow at each edge. Check the hidden search area on forms.
- Compact mode: typing expands it, and the search bar does **not** shift vertically during the swap
- Compact mode: the opening frames show no shortcut fill beneath the query before the buttons emerge
- Compact mode: configure zero through four unique shortcuts, replace/remove them and move them up/down;
  disabling a feature hides its button without losing its configured position, and Settings marks
  it Off in the list and lists it under Off in both menus
- Compact mode: Left/Right traverses Search and the visible buttons without wrapping; Down expands
  Search or opens a selected shortcut, Return opens only a shortcut, and typing/pasting starts Search
- Compact mode: Escape at expanded root clears text and collapses in one press, then closes, under
  both preferences
- Compact mode: a round button per enabled configured shortcut; the
  capsule fills the rest, the whole width with none on. Each summon and each cleared query buds them out
  of the capsule's end, the last one never clipped at the window's edge; with Show animations off they
  appear in place. Mouse and keyboard activation open the command immediately, without a fuse,
  delayed reveal or shortcut shapes beneath the expanded panel. Show Notes opens its window
- Compact mode: arrow navigation tints the selected glass circle and uses a white monochrome glyph;
  inspect its native contour at actual size in both appearances, without a second fill or stroke;
  the left capsule and rightmost button must remain whole through opening, hovering, and selection,
  and expanding/collapsing after a drag must preserve the visible bar’s top-left position;
  Emoji & Symbols uses the same outlined glyph as the launcher in both Light and Dark
- Verify compact selection in the live glass compositor in both appearances; an offscreen view bitmap
  omits the material and cannot prove selection contrast
- Compact Shortcuts settings: command names sit beside their icons; replacement menus and borderless
  move/remove controls work without stretching the labels across the row
- The expanded header leaves even room above the query and below it, before the first section
- With a CJK IME: the placeholder clears as soon as composition starts and the composing text never
  overlaps it; cancelling composition brings the placeholder back, and the list filters only once the
  candidate is committed — check on a second summon too, where first responder never moved
- Typing filters instantly; ↑/↓ move the highlight and scroll it into view without yanking the list
- ⌃N/⌃P move the highlight as ↓/↑ do; ⌃F/⌃B step compact shortcuts or the emoji grid's selection, and the caret elsewhere
- In the emoji grid, ⇧←, ⌥←, ⌘← and ⌘⇧← edit the query while the selection stays put; with one
  result or none, bare ←/→ move the caret
- The highlight always sits on the row ↵ acts on
- With a calculation typed, the calculator card is first and is selected first
- ⌘↵ on a number, unit or money card puts the answer in the search bar with the caret after it, so
  ` * 2` typed straight away extends it — from ⌘K too; a date or time card offers neither
- With macOS set to a decimal-comma region (Italian), `2,3 + 1,5` answers `3,8`, `max(2,5; 3)`
  answers `3`, and ↵ pastes `3,8`; General ▸ Calculator ▸ Number format `English` restores `2.3 + 1.5`
  and re-renders past Calculator History in the chosen format
- Section headers appear in order: Favorites, Applications, System Settings, System Actions,
  Window Layouts, Rooms, Window Management, Custom Commands, Commands
- With a non-ASCII input source active, ⌘K opens Actions; ↑/↓ move it, ↵ activates, Escape closes it
- In either ⌘K Actions panel, typing filters immediately in the bottom search band without changing
  the palette query; sections survive filtering, **No Results** is centred, and no dissolve covers the
  last row. The native caret blinks; mouse drag and ⌘A select text; ←/→ move through it; ↑/↓ still
  move the menu highlight. Escape clears a non-empty query, then closes the menu on the next press
- Every header menu — including Emoji categories and File Search filters — searches from its top
  band. Filtering to fewer rows shrinks the menu
- A long menu opens with unchanged row insets; while scrolling, rows can reach the panel edges
- A click in the palette but outside its menu closes only the menu; a click outside the palette
  closes both, regardless of the menu query; the next summon accepts typing immediately
- Click the menu search field, pause, then dismiss by clicking the other footer control. The next
  click opens that control's menu once and leaves it open, including when the clicks form a double click
- Footer menus are about 30pt wider; their row hover keeps the shared 10pt menu-row corner
- Tab toggles launcher ↔ clipboard; bare Backspace on an empty query backs out of a sub-screen
- Launching an app focuses it; escaping the palette returns focus to the app you came from
- Paste from clipboard history lands in that app, not in Nanocast
- No flash, flicker or reflow on open, and row metrics unchanged

### Clipboard

- A copy appears at the top within about a second; an image copy records a thumbnail
- Search is correct both under and over three characters
- The type filter searches from its top band, retains its active checkmark when matched, and shows
  centred **No Results** without changing the clipboard query; its native field supports selection
- ⌘. pins and the highlight follows the row into Pinned; ⌘⌫ deletes; ⌘↵ copies without pasting
- With enough pins to fill the list, opening it — the first show after launch too — highlights the
  newest clip, centred with pins above; clearing a query or the filter lands there again
- ⌃X deletes the selected entry and ⌃⇧X clears the history, from the list and from an open ⌘K menu
- ⌃⇧X asks first, through Nanocast's own dialog; Cancel and Esc both leave every entry in place
- ↵ pastes into the previous app; ⌥↵ pastes without closing the palette
- ⌃⌘↵ pastes as plain text: a text entry as typed, a file entry as its path rather than the file
- Default action ▸ Paste as Plain Text: ↵ pastes plain, ⌃⌘↵ pastes, ⌘↵ still copies; an image
  entry's ↵ still pastes the image and its ⌘K menu has no plain row
- Share… on a text row opens the share menu beside the palette; AirDrop to a Mac saves `clipboard-share.txt` in Downloads with the full text, and an image row shares the image
- ⇧⌘T on an image row and on an image-file row copies the recognized text, and the ⌘K menu carries
  the same Copy Text row
- The "Reading text…" progress pill appears while the helper runs and is replaced by the outcome:
  **Copied text**, or **No text found** when nothing was recognized
- Copy Text on a vanished row reports by kind — "That file has moved or been deleted." for a
  referenced file, "That image is no longer available." for a pruned blob
- Copy Text works with clipboard text search off: the helper is bundled either way
- Copying something else while "Reading text…" shows leaves that copy on the pasteboard, and the
  pill says **Clipboard changed, text not copied**
- A tall phone screenshot and a full-width Retina screenshot copy each line once, whole, in order
- ⌘Y and ⌘K → Quick Look open a captured image, titled **Image**, and a copied PDF; a text entry, a ZIP and a
  folder have no row and ⌘Y does nothing; Escape and ⌘Y close it onto the same row, and holding ⌘Y keeps it open
- With Quick Look open, deleting the entry from its right-click menu closes the panel
- A copy from an excluded app (Settings ▸ Clipboard ▸ Excluded Applications) is **not** recorded
- Password-manager copies are still not recorded
- Off (Settings ▸ Clipboard ▸ Enable Clipboard History): nothing new is recorded, the launcher rows
  and their shortcuts are gone, the menu-bar row is gone, and Tab rings straight past the screen
- Off then on again: existing clips come back; Clear history erases them while it is still off
- Paste Sequentially, bound to a shortcut: copy A, B, C, and three presses paste C, B, A into
  the field in front; a fourth says **Nothing left to paste**; a new copy or a minute's pause
  starts over from the newest; the history's order is unchanged afterwards; holding the shortcut
  or double-pressing it fast never pastes one entry twice
- A text, link, image and file row each drag into another app; a click still selects, a double
  click still pastes, and a right click still opens ⌘K
- Focus a Nanocast note over a browser text field. Check Paste, Paste as Plain Text, ⌥↵ and
  Paste Sequentially insert only in the note. Leave the note open, focus the browser field
  and check that Paste inserts only there. Repeat with Copy as the default and ⌘↵ for Paste.
- Block a sequential paste after staging its entry. The next press retries the same entry.
  A copy made during the delay must survive and must never be pasted by the pending action.
- Check Return and ⌥↵ in TextEdit, Chrome and a sandboxed app's Open or Save panel. Verify each
  shortcut inserts once in the intended field. Check emoji and file pastes. Change focus or quit
  the target during the delay. No other app should receive a paste.

### Launcher and icons

- Every installed app appears; Settings panes appear under System Settings; running apps show the dot
- Icons render with no placeholder flash on reopen, and Settings ▸ Applications scrolls without hitching,
  even with the scrollbar thumb dragged from end to end in under a second
- An app removed since the last open drops out after a reopen
- Learned ranking still surfaces your habitual result for a short query
- An application row drags onto the Dock and into a Finder window as a copy, never a move, and a
  landed drop hides the palette; a click still launches; no other kind of row drags
- With two copies of one app indexed (same bundle ID, different folders), ↵ on each opens that
  copy, even while the other runs, and only the copy that runs shows the dot. ↵ on a running copy
  reopens it rather than starting a second process. A Window Layout that includes the app reuses
  whichever copy already runs instead of opening the other
- Quit, Restart and Force Quit act on the selected copy and leave its sibling running. Restart
  waits for an app that takes a moment to exit, then reopens that copy; an app that refuses to quit
  (a save sheet left standing) stays open, and Restart relaunches nothing

### Hotkeys

- The palette, clipboard, emoji, File Search and all three Notes shortcuts fire; a per-app shortcut
  toggles that app
- Recording captures a shortcut, and the old binding does not fire while recording
- A conflicting binding is rejected and names its current owner
- A double-tap binding fires; Hyper Key remaps and its status dot is green
- Each Hyper Key choice — Caps Lock and all eight Left/Right modifiers — sends the chord.
  Quick Press is offered for Caps Lock only, with original-key and Escape actions. Hyper Key never
  requests Input Monitoring
- Plug in a second keyboard: Caps Lock is Hyper there too. Change Hyper Key to a modifier while
  disconnected, then reconnect: Caps Lock works normally again
- An unused Escape action still fires after a long hold; Caps Lock ignores very brief accidental
  presses while off, yet any press turns it off. A combo never triggers Quick Press. With Caps Lock
  input-source switching on, a short press switches sources only while Caps Lock is off
- Right Command as Hyper with Left Command held keeps the chord; Left Shift as Hyper with Include
  Shift off sends ⌃⌥⇧⌘K when Right Shift is held with K
- Run Nanocast Dev next to Nanocast: the second reads Blocked and names the first; quitting the
  first hands the Hyper Key over without a relaunch
- Revoke Accessibility while Hyper is live: the key goes back to normal. Grant it again: Hyper
  returns within a couple of seconds without a relaunch
- Lock the screen: Caps Lock types capitals in the password field; unlocking restores Hyper. Sleep
  and wake do the same
- With Raycast running, Diagnostics… lists it as a warning and Hyper keeps working. Turn on Raycast's
  Hyper Key on Caps Lock: Settings reads Taken Over in red, names the keyboards and Raycast, and
  Diagnostics… lists it under Apps Changing Keys
- With Hyperkey running, the status reads Blocked and a HUD names it; quitting Hyperkey restores
  Hyper without a relaunch. Diagnostics… lists BetterTouchTool as a warning when it runs
- Remap Caps Lock in Keyboard ▸ Modifier Keys: Diagnostics… reports it with the keyboard's name
- In a password field, Hyper with Caps Lock shows the Secure Input HUD at once. Turn on Secure Input
  Compatibility: a Hyper shortcut now fires there, and Diagnostics… names the Secure Input holder
- With Secure Input held, record Hyper+J with and without Secure Input Compatibility: both save ✦J,
  never F18 or ⌃J, and a quick Hyper+J leaves Caps Lock off
- Quit Nanocast: Caps Lock types capitals again on every keyboard, the built-in one included
- With Karabiner-Elements running and Caps Lock left alone there, Hyper with Caps Lock still works;
  quit Nanocast and Karabiner's own remaps keep working. Remap Caps Lock in Karabiner instead:
  Diagnostics… reports a Karabiner conflict
- Every binding survives quit and relaunch
- `Enable Commands` off leaves every pane-owned command listed, searchable and firing — Notes,
  Clipboard, Emoji, File Search, Navigation and the two layout commands

### Uninstall

- The launcher's Uninstall action opens the scan screen; the bundle is first, leftovers sorted by path
- Rows appear with no loading copy at any point; folder sizes fill in behind them and totals climb
- Locked rows cannot be checked. Filtering by name still works.
- Revoke Full Disk Access before confirmation and verify that
  protected leftovers stay in place. Use disposable fixtures only.
- Confirming moves items to the Trash and they are **recoverable from it**
- A running app exits before any files move, including a menu-bar app or one launched during confirmation
- An app that refuses to quit leaves every item in place after the grace period
- Search for Accessibility, Device Control and Data Access, and System & App Protection Override.
  All three reach the same row. Its title matches System Settings on 27.0–27.2 and 27.3+.
  Check long titles in compact onboarding. On 27.3, a selected-app grant must never show a green
  all-app grant. Returning from System Settings updates the row without requesting access.
- Without Full Disk Access, check **Open Privacy Settings…** in Permissions and File Search.
  On 27.3 and later, verify the directions are visible without hovering and both buttons open
  Privacy & Security. Select Full Disk Access manually. Earlier systems open it directly.
- With Full Disk Access granted, protected leftovers become selectable; administrator-only items stay locked
- Escaping mid-scan cancels promptly with no spinner left behind
- Hiding and immediately restoring the screen never strands an in-flight file icon as a placeholder

### File Search

- With File Search **off**: Search Files is absent, its shortcut no-ops, and no index folder exists
- Without Full Disk Access the pane shows **Required** and explains how to add Nanocast if it is
  missing. Both ↵ in the palette and the button open Privacy & Security. Choose Full Disk Access on
  27.3 and later. Indexing starts as soon as Nanocast detects access. If macOS requires a relaunch,
  quit and reopen Nanocast and check that indexing starts.
- The first build shows a rising item count in Settings and the palette, then a final count and date;
  Activity Monitor shows the helper's memory, and Nanocast's own footprint is back at its baseline after
- Enabling in Settings exposes Search Files immediately; it persists across relaunch and backup import
- Disabling during a query cancels it, returns the open screen to the launcher and deletes the index
- An empty query lists recent files under home; a filename query returns only entries beneath the scopes
- Files under home rank above system, hidden and bundle files with the same name
- Creating, renaming and deleting a file in `~/Desktop` shows in results within a second
- **Rebuild Index** rebuilds while the old index keeps answering
- Return opens, Command-Return reveals in Finder, and Copy Path keeps the palette open with a HUD
- ⌘Y and ⌘K → Quick Look open an image, PDF, text file and movie, and the movie plays; a `.yml`, `.zip` or
  folder has no row and ⌘Y does nothing
- Escape, Space and ⌘Y close Quick Look onto the same row, and typing reaches the search field
- With Quick Look open, clicking another app closes it and the palette; it also opens over a full-screen app
- A file and a folder drag into Finder as copies and into a browser's upload field; a cancelled drag
  flies back and leaves the palette up, a landed one hides it
- Replacing a query quickly never lets an older result list overwrite the current query
- A broad `.` search can be scrolled end to end; leaving it releases its fitted icons, and repeating the
  cycle does not raise the post-close memory floor
- Replacing the whole disk with one folder narrows results to it after the rebuild; restoring the default
  brings them back
- A cleared scope list returns nothing and never hangs
- A missing scope shows the warning triangle without failing the rest of the index
- The pattern field takes a click; **Add** and Return add `*.log`, which takes effect after the rebuild
- **Add Folder…** adds a `~/…` pattern, and that folder's files leave the results after the rebuild
- Built-in ignore rows carry no remove button; user rows do, and a duplicate or blank is refused
- Recording a shortcut opens the palette straight into File Search, hidden from the launcher or not
- Search Files is absent from Settings ▸ Commands, and `Enable Commands` off leaves its shortcut live
- Export, clear both lists and the shortcut, re-import: all three return, defaults undo not duplicated
- **Include file results in the launcher** off (the default): a typed filename lists no Files section
- **Include file results in the launcher** on: three or more characters list up to five files below Results; two do not.
  ↵ opens, ⌘↵ reveals, the copy, paste and ⌃X chords act on the row, and a row drags out as a copy
- With Pop to Root Search delayed, close and reopen before the timeout: the launcher keeps its query
  and file results. Let the timeout expire, or use Immediately: reopening starts with an empty query

### Notes

- With Notes **off**: all three commands are absent, their shortcuts no-op, and the Notes directory is
  not created
- Enabling in Settings projects Show Notes, Create Note, and Search Notes immediately; the pane's
  visibility checkboxes and recorders are the only ones — Settings > Commands lists none of the three
- Show Notes opens the last active note and focuses an already visible window without hiding it
- Create Note makes one unique Untitled file, including as the first action in an empty channel
- Command-P and the Browse button focus search, arrows move selection, Return opens, and Command-N
  creates
- Empty switcher search reads the complete recent list; title and body searches rank correctly and a
  superseded query never publishes
- An Untitled note titles itself from its first line as it is typed, in the title bar and — after the
  autosave — in the browse list; naming it replaces that, and clearing the name brings it back
- Inline rename updates the Markdown filename without changing source, and starts from that filename
  even where the row shows a derived title; collisions receive a suffix
- Delete confirms through Nanocast, moves the file to Trash, and selecting another note never loses an
  unsaved edit
- An existing `Floating Note.md` appears as an ordinary note without conversion
- A note using every construct renders in Dark and Light: sized headings, emphasis, strikethrough,
  inline code, coloured links, bullets, numbers, checkboxes with space between tasks, lists nested at
  two and four spaces, quote bars, a code band with its language label, and a rule
- The caret's line shows raw Markdown in the tertiary colour and re-renders when the caret leaves; a
  multi-line selection reveals every selected line, and Select All shows the whole source
- Dragging a selection across rendered lines does not jump under the pointer; the lines reveal on
  mouse-up
- Clicking another app renders the whole note; clicking back reveals the caret line again
- Inside a code block both fences show and Markdown inside it stays literal
- A table shows as its literal source in the code font, with no styling inside it; adding the `| --- |`
  row under existing rows turns them all into the table at once
- Bullets, numbers and checkboxes are a neutral gray, bullet, numbered and task items are evenly spaced,
  and revealing a bullet or numbered line leaves its text where it was
- A checkbox click toggles without moving the caret, autosaves, and Command-Z restores it; the file on
  disk shows `[x]`
- A link click opens the browser, a click at the label's edge places the caret, a `file:` link does
  nothing, and a link on the caret's line is editable text
- Return continues and leaves lists and quotes, Tab and Shift-Tab nest, ordered lists renumber, `[] `
  becomes a task, and every formatting shortcut works and undoes in one step
- Pasting a URL over selected text makes a link; pasting anything else is plain text
- Copy from a rendered line pastes raw Markdown into another app; dictated text lands inside a
  rendered note and is styled at once
- The derived title of an Untitled note shows no Markdown markers
- A narrow window wraps list items under their text, not under the marker
- A bullet, task or numbered item whose first word is wider than the window keeps a whole marker on
  its first line of text, and its checkbox toggles where it is drawn
- Typing new lines, wrapping text, and pasting grow the note vertically without changing its width,
  and deleting shrinks it back to the 180pt floor; the top edge stays put until growth reaches the
  screen's bottom, then the window moves up. It stops at 860pt or the screen's usable height and
  scrolls. A dragged height holds through typing, note switches and a relaunch, and Fit Window to
  Note in the title bar fits the window again; a width-only drag never stops fitting. Switching
  to a shorter note shrinks it. Repeat with rendering on and off, Find and the formatting bar open,
  and on a secondary display
- Typing, Return and Delete in a bulleted list, in its last item and in the middle, grow or shrink the
  window by whole rows and never shrink it for a frame, scroll the first line away or flash the
  scrollbar
- Click just before the first letter of a bullet item, again and again, and type: the text always
  joins the item, never lands before its `- `. →, ⌘← and ↑ onto the item stop at its first letter,
  and ← from there moves to the end of the line above. On another line, click right at the edge of
  bold or code text: the caret sits beside it, never between its hidden `**` or backticks
- With Render Markdown **off**, the note is fully literal (markers visible, links inert, task syntax
  plain) and Return, Tab, Delete, and formatting-looking shortcuts keep native plain-text behavior;
  flipping it back re-renders without dirtying the note or touching undo
- Edit one note, switch to a shorter note, then Undo and Redo: the new note remains intact and the app
  does not terminate
- With rendering on and off, ⌘Z undoes and ⇧⌘Z redoes typing, deletion and paste while another app's
  menu bar is visible; both update the footer and autosave the restored source. Editing after undo
  discards redo; reopening a note after switching away starts with no history
- Marked-text input, emoji, combining marks, Copy, Cut, Paste, Select All, Undo, and Redo preserve
  exact source; ⌘F finds occurrences in the active note with rendering on and off, and Escape closes
  the find bar before hiding Notes
- An empty note shows `Start writing…`; ⌘F moves it below the find bar without overlap, and closing Find
  restores its position. The footer's word and character counts are right after typing, pasting and
  undoing, and after switching notes
- With Render Markdown and Show Formatting Bar on, the band under a note holds the word and character
  counts on the left and the round formatting button on the right; with either setting off, the old
  centred counts footer is back and nothing else moved
- The bar starts collapsed, ⌥⌘T and the round button both expand and collapse it, the buttons slide out
  from behind that button, and the state survives switching notes, hiding the window and a relaunch
- Every bar button applies its formatting, undoes in one step with ⌘Z, and autosaves; clicking keeps the
  caret where it was and the caret's line stays revealed
- Buttons light for the selection: inside bold, on a list, quote, heading or code line; clicking a lit
  button removes that formatting and the button goes dark
- Hovering a button shows its name and shortcut above it, fully visible and not clipped by the capsule;
  the heading button's tooltip does not show while its menu is open
- The heading menu opens above the capsule, aligned to its left edge, shows the current level checked,
  and applies a level on click; it closes on Escape, on a click anywhere in the note window (including
  the heading button itself, which must not reopen it), on typing, on ⌘P, and when another app is clicked
- At the smallest window size all eleven controls show and the counts are hidden, the note's text keeps
  its inset in both states, the heading menu still opens in full above the capsule, and widening the
  window brings the counts back
- ⌥⌘C and ⇧⌘B toggle a code block and a quote; with Render Markdown off they do nothing special
- Settings > Notes > Show Formatting Bar is disabled while Render Markdown is off, Settings search for
  "formatting" lands on it, and a backup round trip restores it
- With Show in Menu Bar on, the Notes icon appears at once; a click shows Notes and a second click
  hides it, and right-, Control- and Option-click open Create Note and Search Notes. Turning the
  setting or Notes off removes the icon, and a ⌘-dragged position survives a relaunch
- With VoiceOver, the bar reads as "Formatting" with each button named, lit ones as selected, the round
  button announcing Expanded or Collapsed, and the heading button its level; menu rows read their titles
  and the current one as selected
- Traffic lights sit top-left, the title is centred **on the window**, and the capsule is top-right, all
  on one line; the yellow light is disabled and green zooms
- Each capsule button shows a hover capsule and a native tooltip, and fires its action
- Dragging the title bar moves the window and dragging an edge resizes it; both survive relaunch
- Clicking another app leaves the panel visible; Escape, Command-W, and the red light hide it
- Command-Q does nothing anywhere; with Settings in front, Command-W closes Settings
- Hiding restores the previous external app or Nanocast window
- Open Notes Folder opens Finder with the active Markdown file selected, or the folder with no note
- Hide a saved checklist, reset its boxes in another editor, and reopen: the boxes match the file
- Reopen an unchanged note: Undo still works; an external content change starts fresh history
- Remove the active file while hidden: reopening selects a remaining note or shows the empty state
- Deleting every note closes the browse list and leaves one clean empty state with no counts;
  Command-N from there creates and selects one note
- The browse list fades only at its bottom edge and rests opaque once it reaches the end
- Quitting inside the debounce window saves the last edit
- Over a light desktop, the corner matches the palette's, the shadow follows it, and no dark edge shows
  around the glass controls

### Calculator and currency

- `2+2` shows a card; ↵ copies and records to history; unit and date conversions work
- In Calculator History, ⌃X deletes a row and ⌃⇧X clears the history behind a confirmation
- A currency query answers from the cached snapshot; with the cache cleared and no network it reports
  rates unavailable rather than guessing
- A bare amount (`1 usd`) answers in the Mac's region currency, and follows a change to
  System Settings ▸ General ▸ Language & Region without a relaunch — and nothing prompts for location
- A crypto query (`1 btc`, `0.5 sol to eur`) answers, and `1 usd to btc` stays in plain notation
- `1000 usd in eur/12` converts and then divides; copying preserves the euro amount and code.
  `100km/h in m/s / 2` retains the compound target, and `1000 usd in eur / 0` stays silent

### File favorites

- In Search Files, use ⌘K → Add to Favorites on a folder and ⇧⌘F on a file. Open root search with an
  empty query: both appear with app favorites in insertion order, including after relaunch.
- Move files and apps across each other with ⌥⌘↑/↓ and the matching menu actions; selection follows
  the moved row. Remove a favorite through either path; selection stays within Favorites.
- Hold ⌘ and check that each displayed ⌘1–⌘0 opens that favorite, including from the compact palette.
  The chords slide in from the trailing edge and vanish at once on release; ⌘, never shows them before
  Settings opens, even with ⌘ held past the delay.
- Search for a saved filename, including a short query and accented text: the favorite appears once.
  Turn off launcher file results and verify saved files remain available. Disable File Search and verify they disappear.
  Re-enable it: their order returns.
- Export and import settings: the mixed order survives. Move or remove a saved file: opening reports
  the failure and Remove from Favorites still works.

### System actions and window management

- A confirmation-gated action (Restart, Quit All) confirms, showing the subject's own glyph
- Restart and Shut Down follow "Reopen windows when logging back in": after logging back in,
  apps and windows reopen with it on and stay closed with it off. Check both actions and settings
  from the launcher and a global hotkey
- Empty Trash confirms while Finder's "Show warning before emptying the Trash" is on, and runs
  without a dialog once it is off
- Volume actions show the volume HUD; everything else shows the message pill
- Toggle Microphone Mute works from the launcher and a global hotkey with the palette closed;
  its pill reports Microphone Muted / Microphone Unmuted, input audio follows that state, and input
  gain and output audio stay unchanged. Switch the default input and repeat; an unavailable or
  externally controlled mute reports failure. Rapid repeats while a change is pending are ignored
- Holding a bound hotkey does **not** stack dialogs
- Lock Screen locks from a global hotkey with the palette closed, including a Hyper-key binding
- Window commands move the window you were last in; cycle-on-repeat steps ½ → ⅓ → ⅔
- "Top Half" lands flush with the top of the visible frame, on a secondary display too
- A command with the Notes window focused places Notes, not the app behind it
- Cycling, Restore, custom sizes and display moves all work on Notes and on Settings
- Fullscreen on Settings toggles it; on the Notes window it does nothing
- With the note switcher open a command places Notes; the switcher and HUDs are never placed
- Rooms: create one from Switch Room; ⇥ glides the preview through its layouts; ↵ lands its windows
  with the gap, hides other apps and parks their extra windows; quitting, `kill -9` then relaunching, and
  turning Window Management off each bring every window back.
  Repeat on two displays and with Reduce Motion on
- Rooms by shortcut: entering one shows the room HUD (never with the preview); Switch to Previous
  Room toggles between the last two, including two presses during the first transition. With a
  different room previewed, the shortcut fades that preview and shows the destination HUD. Tidy
  Current Room puts moved windows back
- On 27.3, revoke access while reading menus or viewing window rows. Check that old rows cannot
  activate the app. Allow one editor and exclude another, then run a layout with both. The excluded
  one must never launch or gain focus. Enter a Room with both and verify that other windows stay
  visible.

### Search visibility and import setup

- Assign a shortcut to Search Emoji & Symbols. Clear its checkbox and verify the command
  leaves search, the shortcut stays editable and works, and the hidden state is explained.
- Hover over the first checkbox in Emoji & Symbols and one in Applications. The small **Show in
  search** tooltip should be centered above the tick, fully visible and gone on mouse exit.
- **Enable Emoji Search** starts on. Turn it off with the picker open and check that the launcher
  returns, the compact button disappears and the shortcut stops working. Turn it on again and
  verify the same shortcut, hidden state, compact slot, pins and appearance return.
- Repeat with Search Files. Turn off File Search and verify the saved shortcut stops dispatching.
  Turn it back on and verify that the shortcut returns with the original search visibility.
- Disable a custom command with its switch. Verify its shortcut stops.
- Import a Raycast export in onboarding and in Backup. Check the summary, unsupported bindings,
  the current owner of any conflicting shortcut, and the absence of unchecked categories.
- Restore a Notes-only archive from the launcher. Verify setup is offered if Notes is off and
  returning to Backup after visiting another pane retains the report until Done.
- With shortcut monitoring unavailable, restore a double-Command launcher shortcut and a hidden
  double-Shift Emoji shortcut. Check for one **Modifier-only shortcuts** access request. After
  granting access, the request disappears and the Emoji row says the shortcut still works.

### Screenshot

- Capture Screenshot from the palette: the frozen screen covers the menu bar, the palette is not in it, and Reduce Motion shows no zoom
- Hover highlights the window under the cursor, a click takes it, and ⌘A takes the display
- The cursor is a crosshair over the screen, a resize arrow over an edge, a hand inside the area and an arrow over the toolbar, while another app stays frontmost
- The loupe follows the cursor, flips at the display edges, and C copies the same hex that Digital Color Meter shows in sRGB
- A click on a window that another window covers copies the whole window, with transparent corners and no shadow
- Every tool draws what its row in [features/screenshot.md](features/screenshot.md#tools) says, and the copied PNG matches the overlay
- Text typed with the Pinyin input method shows its candidate window above the overlay
- A pin opens over the area, drags, zooms with scroll and pinch, copies with ⌘C, and closes with Esc
- ↩ copies a PNG with the exact pixel size of the area, which clipboard history records, and ⌘S saves one to the save folder
- With an area, Esc copies the same PNG as ↩, and the ✗ button closes without a copy. With no area, Esc closes
- A scrolling capture of a browser page and of a long Notes note scrolls to the end by itself, and copies one long image with no repeated or missing rows and one copy of a sticky header
- A scrolling capture opens the long image in the editor at the end of the page and on ✓. It scrolls, the handles crop it, every tool draws on it, and the copied PNG has the cropped size
- During a scrolling capture, nothing scrolls before Start, Space stops and starts it, the border and the bar are not in the image, Esc copies, and moving the mouse neither stops it nor ends up in the image
- On two displays with different scales, each overlay lines up 1:1 with its screen
- After the capture closes, `footprint -p "Nanocast Dev"` reports the value it had before the capture

### Settings and backup

- General → Automatically check for updates defaults on; turn it off and relaunch: it stays off,
  no background check or update offer occurs, and Check for Updates still works. Re-enable it:
  checks resume. Settings search for "updates" reveals the toggle; settings.json edits and a backup
  round trip preserve the choice.
- Settings → About shows the update row: "Last checked" with a relative time after a check, "Checking
  for updates…" while Check Now runs, and the local-build line in a Dev build
- Every pane renders and the sidebar switches without flicker
- Activity Monitor shows a Nanocast Dev (Settings) row while Settings is open, and it is gone a moment
  after the window closes; the main app's own footprint stays flat after visiting every pane
- Settings comes to the front from the menu bar, ⌘, in the palette, the launcher's Settings command,
  About, and the Dock icon's reopen
- ⌘Q in Settings closes only Settings; quitting or killing the main app closes Settings too
- Close Settings and immediately open it on another pane. The new process lands on the requested
  pane. Repeat after saving a shortcut and verify the shortcut is still bound.
- Rebuild the Debug app while it runs, then open Settings: a relaunch dialog appears instead, and
  Relaunch brings back a Nanocast whose Settings opens
- Quit Nanocast from the app menu with a note edited a moment before: it exits
  within a few seconds with the note saved, and a second ⌘Q during that wait changes nothing.
  Relaunch from the update pill or the rebuild dialog brings back one responsive Nanocast after the
  old one has gone, and the relaunch opens the palette; opening it again from Finder shows it too
- While a shortcut records in Settings, the main app's shortcuts stay silent (⌃Space opens nothing and
  the recorder reports the conflict); `kill -9` the Settings process mid-recording and they work again
- A palette editor opened from Settings (custom command, room) saves, and the
  pane lists the change; a delete in the pane leaves the launcher at once
- Saving a new custom command shows a "… created" HUD, and saving an edit shows
  "… saved", whether the editor closes or returns to its browser; a failed save shows none
- Favorite a launcher item while a Settings deletion confirmation is open for a different favorite.
  Confirm the deletion and verify the new favorite survives.
- Mirrored status updates live: File Search indexing, Hyper Key status and diagnostics, and the
  update check
- A feature switch takes effect in the launcher immediately; every setting survives relaunch
- Export produces a `.nanocast`; import applies it and reports a per-category summary, and the
  launcher shows the imported ranking, frequent emoji, calculator history, pins, notes and clips at once
- Untick a category on export, and the import picker greys that row out rather than offering it
- Untick a category on **import** and confirm it did not arrive, while the ticked ones did
- An image clip round-trips and still renders; the archive can then be deleted without breaking it
- A file whose `manifest.json` `format` was hand-edited is refused **with a message naming it**
- Cancelling the save panel leaves nothing in `~/Library/Caches/com.nanocast.app.dev/backup-staging/`
- **`clipboardTextSearchEnabled` is not in the exported file**, and importing does not enable clipboard
  text recognition

### Clean install

The realistic storage failure is a store that crashes on an absent file rather than starting empty.
Wipe the Dev channel and check that path directly:

```sh
rm -rf ~/Library/Caches/com.nanocast.app.dev
rm -rf "$HOME/Library/Application Support/com.nanocast.app.dev"
rm -rf ~/.config/nanocast-dev
defaults delete com.nanocast.app.dev 2>/dev/null || true
tccutil reset Accessibility com.nanocast.app.dev 2>/dev/null || true
```

- Launches with every store directory absent — no crash, no hang; onboarding runs
- The onboarding intro dims only the display where the wizard opens. The window is revealed from
  the logo, at the launcher's default position on that display. The soft circular edge is the only
  part of the window that fades. The logo stays visible throughout. The menu bar and the desktop
  brighten together, and the native shadow becomes visible as the dimming clears. With Reduce
  Motion or Nanocast animations disabled, the wizard appears directly with its shadow
- Welcome leads straight to the pasting step. Without Accessibility, Skip continues to import, and
  Grant Access or Return opens System Settings. Once access is granted, Skip goes away and the button
  becomes Next. Each short page is centered between the top of the window and the footer. Next and
  Back slide the pages in opposite directions.
  Escape leaves the wizard open on every step. Closing the wizard opens the launcher, as Get
  Started does, and onboarding does not return on relaunch. Quit Nanocast partway, during the intro
  or on any step: the next launch shows onboarding again from the intro. Settings › General ›
  Welcome guide › Show Again replays it from the intro, in front of the Settings window.
- Try both the Raycast file picker and a Finder drop. A recognized export shows its passphrase field.
  The passphrase field keeps the system focus ring, hidden and visible. Toggling the eye while
  editing keeps the selection.
  Before an export is chosen, Skip is violet and Return skips the step.
  Return activates Import once a passphrase and at least one category are set.
  Open and close the category row: check the chevron rotation and the scroll in both directions.
  Click anywhere on a category tile to toggle it. Selected tiles and Select All use Nanocast violet.
  Click the selected file row to replace the export. Its × clears the passphrase and selection.
  The export stays on disk.
  Choosing an invalid file hides the passphrase and categories.
- On the last step, check Launch at login reflects the current setting after importing or skipping.
  Without clicking anything, hold modifiers: the keys follow them. Type a shortcut: it is saved at
  once and survives Back and Next. Type one Nanocast already uses: the card names its owner. A lone
  modifier tap records nothing; a double tap does. Without Accessibility, a double tap shows the
  Grant Access notice and pressing it again does not finish onboarding; granting clears the notice.
  Press the saved shortcut and verify the keys respond before the palette opens, ready for typing.
  Onboarding has no Dock entry.
  With no binding, check that ⌘ Space is offered when available. With Spotlight on ⌘ Space, Replace
  Spotlight binds ⌘ Space and unticks Spotlight in System Settings › Keyboard › Keyboard Shortcuts;
  it stays off after logging out and back in. Undo ticks it again and clears the binding. With
  another app using ⌘ Space, Replace Spotlight leaves Spotlight on and shows the warning below the
  keys; record a different shortcut. Return activates the violet Get Started button even without a
  binding.
  Settings still adds a Dock entry while open and removes it when the last ordinary window closes
- Palette opens and lists apps; clipboard, custom commands and calculator history are all empty
  and all accept a first entry
- Notes creates no directory until Show, Create, or Search is first used, then accepts its first edit
- **Every setting shows its intended default.** Walk the panes: this is what catches a broken
  absence-versus-`false` read
- Quit and relaunch: everything created above persisted
- Nothing was written outside `com.nanocast.app.dev/`. Channel isolation is not negotiable — a Dev build
  writing into the stable app's directory is a defect even though the data is disposable

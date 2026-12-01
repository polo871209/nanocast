# Development

The local loop: set up, build, run, regenerate. Shipping a build is [release.md](release.md);
verifying a change is [testing.md](testing.md).

## Requirements

- macOS 27 or later, on Apple silicon.
- Xcode 27 with Swift 6.4 or later. Both package manifests require Swift tools 6.4.
- SwiftLint for linting (`brew install swiftlint`).
- Node, for the generators and the local stub servers some test suites start. It is the only
  scripting runtime here; building the app still needs none of it.

## First-time setup

Create the `Nanocast Self-Signed` code-signing identity once. Builds sign with it, which is what keeps
macOS from forgetting the Accessibility grant on every rebuild. Follow **[signing.md](signing.md) §1**,
a few `openssl`/`security` commands.

That is the whole required setup. Editor configuration is personal and the repo does not prescribe it;
the section below is a note for anyone who wants it, not a step.

## Build & run

```sh
open Nanocast.xcodeproj    # then ⌘R
```

Or build the dev channel and restart it in one step, with [just](https://github.com/casey/just) (`brew install just`):

```sh
just dev
```

`just dev` builds to the fixed `build/DerivedData` path that keeps the TCC grants, quits a running `Nanocast Dev`, and opens the new build.

Or from the command line:

```sh
xcodebuild -project Nanocast.xcodeproj -scheme Nanocast -configuration Debug \
    -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath build/DerivedData build
```

`xcodebuild` uses whatever `xcode-select` points at; if that's the Command Line Tools rather than
Xcode, prefix with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` (the SwiftUI
`@State`/`@FocusState` macros need Xcode's macOS platform).

The committed `Nanocast.xcodeproj` owns the app bundle, entitlements, signing and helper embedding.
Edit project settings in Xcode or in `project.pbxproj` directly. [Package.swift](../Package.swift)
gives SwiftPM the app sources as a library for indexing and tests. Launch the app through Xcode so it
has a bundle identity. Xcode uses the package's `FileIndexing` and `ProcessIO` libraries and the
`CalculatorEngine` package under `Packages/`. Both Xcode and SwiftPM discover files in their target
folders automatically. Add new app sources in `Nanocast/`, helper code in `Helpers/<target>/` and
shared library code in `Sources/<module>/`.

The app target builds and embeds `ClipboardTextHelper` and `FileIndexHelper` under `Contents/Helpers`,
signing each on copy. Build the app scheme to include them; copying only the main executable omits OCR
support and file indexing. Each helper's executable name stays fixed, so it never follows the app's
product name.

### The dev channel

Debug builds are a separate channel: **`Nanocast Dev.app`**, bundle id `com.nanocast.app.dev`. Every
persisted thing is keyed by bundle id — `~/Library/Preferences/<id>.plist` (settings and hotkey
bindings), `~/Library/Application Support/<id>/` (the onboarding marker, Notes,
clipboard history, calculator history, launch ranking and frequent emoji; Notes unless a folder is
chosen),
`~/Library/Caches/<id>/` (exchange rates, the update check, staged downloads), the
`~/.config/nanocast-dev/settings.json` (`nanocast` on stable), the `SMAppService`
login item, and the Accessibility / Input Monitoring (TCC) grants, so a local build can neither read
nor clobber an installed app's state, and both run side by side.

**What earns a place in Caches is refetchable, and nothing else.** Anything the user would notice the
loss of goes in Application Support: `~/Library/Caches` is excluded from Time Machine and the system
reclaims it under disk pressure without saying so.

Consequences worth knowing:

- The dev build asks for Accessibility on its own the first time, and starts with **no** hotkeys bound
  and onboarding unseen. Grant and bind once; it persists across rebuilds, because the fixed build path
  and the `Nanocast Self-Signed` identity keep the TCC grant alive.
- Don't bind the same global hotkey in both; whichever registered first wins.
- The Hyper Key's Caps Lock remap lives on the keyboards, which are **shared, not per-bundle**:
  enable Hyper in one build at a time so their keyboard owners do not compete. An identical mapping
  already installed by another build is left unowned.

### Debugging Settings

Settings runs as a second instance of the app, started with `--role=settings` and linked to the main app
over its stdin and stdout, so it cannot be launched on its own. Open Settings, then attach Xcode's
debugger to that process (Debug › Attach to Process, the `Nanocast Dev` entry whose arguments name the
role). See [architecture.md](architecture.md#the-settings-process).

## Editor

Xcode works out of the box. For VS Code, open the repository root with the
[Swift extension](https://marketplace.visualstudio.com/items?itemName=swiftlang.swift-vscode).
Choose Xcode under **Swift: Select Toolchain** if the extension is using Command Line Tools.
SourceKit-LSP reads the root manifest and indexes the workspace in the background. Saving a new
Swift file in a target folder is enough to include it.

### Tests in the editor

Xcode's test navigator lists and runs the suites with no setup. In VS Code, open **Testing** in the
activity bar. **Run All Tests** runs the app and the package together. Expand
**NanocastTests → Clipboard → Search** to run just the clipboard search tests.

To run a [desktop test](testing.md#end-to-end-ui-tests), expand **NanocastEndToEndTests →
DesktopTests** and choose a feature or a single test. Xcode's `NanocastEndToEnd` scheme runs the
selection. Each palette flow runs in compact and expanded mode. Run All skips UI automation so
it won't take focus.

## Linting

```sh
./Scripts/lint.sh          # lint and check formatting for the whole project
./Scripts/lint.sh --fix    # auto-correct the mechanical subset and format, then lint
```

`lint.sh` runs three checks, and any failure blocks:

1. `swiftlint lint --strict`, so every [SwiftLint](https://github.com/realm/SwiftLint) violation is an error and no warning can pile up.
2. `./Scripts/format.sh --check`.
3. `node Scripts/check-settings-search.js`.

`.swiftlint.yml` excludes every `*.generated.swift` file and the two off-limits files in `DesignSystem/Scrolling/`. Its rules catch defects and leave layout to swift-format. The comment policy in [standards.md](standards.md#comments) is not among its rules. Three rule decisions are easy to undo by mistake:

- `empty_count` is disabled. `LauncherRankingRecord.count` is a hit count, not a collection count, so its `count == 0` to `isEmpty` rewrite does not compile on it.
- `optional_data_string_conversion` is disabled. Every `String(decoding:as:)` call site wants invalid UTF-8 repaired, and the suggested `String(bytes:encoding:)` returns nil instead.
- `force_try` is an error. An AX value is narrowed with `unsafeDowncast(_:to:)` after a `CFGetTypeID` check, because `as?` to a CF type does not compile and `as!` fails `force_cast`.

No CI runs this script, so run it locally before a change lands.

## Formatting

```sh
./Scripts/format.sh            # format Swift sources, tests and package manifests in place
./Scripts/format.sh --check    # report what would change, write nothing (exit 1 if any)
```

`swift-format` from the Xcode toolchain is the formatter. It is the same binary sourcekit-lsp formats with, so ⌘S in VS Code and this script cannot disagree. `.swift-format` at the repo root tunes it to this tree. Its `lineLength` of 130 matches SwiftLint's `line_length`, so code the formatter accepts never fails lint. Without the file, the stock configuration uses 2-space indent and rewrites every file.

Every `*.generated.swift` file and SwiftPM build directory is excluded: formatting one is hand-editing it, and the next
`node Scripts/gen-emoji.js` would revert it. swift-format also refuses any file that does not parse, so
a failure from either command is a syntax error rather than a tooling problem, and it is why ⌘S looks
like it does nothing while a file is mid-edit with unbalanced braces.
The two protected scrolling primitives, `EdgeDissolve.swift` and `ThinScrollbar.swift`, are also excluded.

## Generated data

Three Swift files are emitted by scripts and must never be hand-edited. Each downloads its source, so
run them online, then commit the result:

```sh
node Scripts/gen-emoji.js            # -> Nanocast/Features/Emoji/Model/EmojiData.generated.swift
node Scripts/gen-currencies.js       # -> Packages/CalculatorEngine/Sources/CalculatorEngine/Currency/CurrencyData.generated.swift
node Scripts/gen-countries.js        # -> Packages/CalculatorEngine/Sources/CalculatorEngine/Dates/CountryZoneData.generated.swift
```

Pass `gen-emoji.js` a directory to keep the downloads between runs:
`node Scripts/gen-emoji.js /tmp/emoji-sources`.

`gen-countries.js` joins IANA's `zone.tab` with CLDR's `en` territory names on the ISO 3166 code. Re-run
it when IANA adds or moves a country's zone; see [calculator.md](features/calculator.md#time-zones).

`gen-currencies.js` joins three sources on the ISO code: the **fiat rate feed**'s own quote list (the
same feed `CurrencyRateStore` fetches rates from, so the table and the rate source cannot drift apart),
**Unicode CLDR**'s `en` currency data, which supplies display names, signs and the singular/plural
noun, and **CLDR's supplemental currency data**, which says which codes are still spent anywhere. That
last one is not optional: the feed carries no retirement metadata and quotes codes their countries
abandoned years ago. Both CLDR files are read from the pinned `cldr-json` checkout rather than the
host's `Intl`, whose output shifts with the local ICU version and would make the file unreproducible.

Only unambiguous data is emitted. Anything two currencies claim (`dollars`, `pounds`, `krona`) is
left out and decided by hand in `CalcCurrency.contested`. The crypto tickers aren't generated at all:
they have no external source of truth, so `CalcCurrency.crypto` is hand-written, and that same list is
the set of symbols the fetch asks for. Re-run the script when a currency is added or retired; nothing
breaks in the meantime, since an unquoted code just reports "no exchange rate".

## Sync with upstream Tinycast

`main` is an untouched copy of upstream Tinycast. Your work lives on `nanocast`, the default branch, on top of a snapshot commit named `Rename upstream <sha> to Nanocast`. That commit is `main` after `Scripts/rename-upstream.sh` renamed every Tinycast name, path and bundle id to Nanocast.

To take new upstream changes:

1. Sync `main` with upstream: `gh repo sync polo871209/nanocast --branch main`. Never commit to `main`.
2. Run `./Scripts/sync-upstream.sh` on `nanocast`. It renames the new `main` into a fresh snapshot and rebases your commits from the old snapshot onto it.
3. Run the suites (see [testing.md](testing.md#the-test-suite)), then `git push --force-with-lease`.

To have an agent run the sync, resolve the conflicts and drop upstream changes to removed features, run `/skill:syncing-upstream`. It stops before the push so you can review.

The rename runs on both sides, so only real upstream changes can conflict. The script turns on `git rerere`, so a conflict you resolved once resolves itself next time. If `Nanocast.xcodeproj/project.pbxproj` conflicts, resolve it like any other file and check it with `plutil -lint`.

If a rebase step stops on conflicts, run `./Scripts/port-upstream.sh <sha>...` with the upstream commits you keep. It deletes the paths your commits deleted, takes your version of every other conflicted file, and merges each kept commit's renamed change into it. It stages every file that merged cleanly and prints the files that still hold conflict markers.

Links to `abue-ammar/tinycast` keep pointing upstream. Fork identity lives in `.github/workflows/release.yml`, `Scripts/release-notes.sh`, `ReleaseFeed.repository`, the About window links, `README.md`, `LICENSE` and `NOTICE.md`.

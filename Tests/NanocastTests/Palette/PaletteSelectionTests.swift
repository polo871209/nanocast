import CalculatorEngine
import Foundation
import Testing

@testable import FileIndexing
@testable import Nanocast

extension PaletteSuite {
    @MainActor
    @Suite("Selection")
    struct PaletteSelectionTests {
        @Test(arguments: [
            (0, 0, 0), (0, 7, 0), (1, 3, 0), (3, Int.min, 0), (3, -1, 0),
            (3, 1, 1), (3, 2, 2), (3, 3, 2), (3, Int.max, 2)
        ])
        func selectionStaysWithinTheVisibleRows(_ count: Int, _ selection: Int, _ expected: Int) {
            let state = PaletteState()
            state.selection = selection
            #expect(state.clampedSelection(rowCount: count) == expected)
            #expect(state.selection == selection)
        }

        @Test func anEmptyLauncherHasNoSelectableRows() {
            let rows = LauncherScreen.makeRows(card: nil, favorites: [], results: [], files: [])
            #expect(rows.isEmpty)
        }

        @Test func aCalculatorCardCanBeTheOnlyRow() throws {
            let answer = try #require(
                CalcEngine.evaluate(
                    "1+2", now: Date(timeIntervalSince1970: 0), calendar: Calendar(identifier: .gregorian)))
            let rows = LauncherScreen.makeRows(card: .calc(answer), favorites: [], results: [], files: [])
            #expect(rows == [.calc(answer)])
        }

        @Test func aColorCardPrecedesAllResultKindsWithoutSelectableHeaders() {
            let color = ColorValue(red: 1, green: 0, blue: 0)
            let app = entry("Paint", kind: .application)
            let command = entry("Colors", kind: .customCommand)
            let rows = LauncherScreen.makeRows(
                card: .color(color), favorites: [], results: [app, command], files: [])
            #expect(rows == [.color(color), .entry(app), .entry(command)])
        }

        @Test func favoritesLeadTheResults() {
            let file = FileSearchResult(
                url: home.appending(path: "Notes"), isDirectory: true, homeDirectory: home)
            let app = entry("Mail", kind: .application)
            let result = entry("Settings", kind: .systemSettings)
            let rows = LauncherScreen.makeRows(
                card: nil, favorites: [.file(file), .entry(app)], results: [result], files: [])
            #expect(rows == [.file(file), .entry(app), .entry(result)])
        }

        @Test func returningToSearchFollowsTheCommandWhenItsVisitChangesTheOrder() throws {
            let calculator = LauncherScreen.Row.entry(CommandCatalog.makeEntry(.calculatorHistory))
            let clipboard = LauncherScreen.Row.entry(CommandCatalog.makeEntry(.clipboardHistory))
            let state = PaletteState()
            state.query = "hist"
            state.selection = 1
            state.launchingEntryID = clipboard.id
            state.push(mode: .clipboard)
            state.launchingEntryID = nil

            try #require(state.pop())
            #expect(state.restoredLauncherSelection(in: [clipboard, calculator]) == 0)
            #expect(state.restoredLauncherSelection(in: [calculator, clipboard]) == 1)
            #expect(state.restoredLauncherSelection(in: [calculator]) == nil)
            state.query = "history"
            #expect(state.restoredLauncherSelection(in: [clipboard, calculator]) == nil)
        }

        @Test func fileHitsStayDistinctFromTheirMatchingEntries() {
            let app = entry("Paint.app", kind: .application)
            let file = FileSearchResult(url: app.url, isDirectory: true, homeDirectory: home)
            let rows = LauncherScreen.makeRows(card: nil, favorites: [], results: [app], files: [file])
            #expect(rows == [.entry(app), .file(file)])
            #expect(Set(rows.map(\.id)).count == 2)
        }

        private let home = URL(filePath: "/Users/tester", directoryHint: .isDirectory)

        private func entry(_ name: String, kind: AppEntry.Kind) -> AppEntry {
            let url = home.appending(path: name)
            return AppEntry(
                id: kind == .application ? url.path : name, name: name, url: url, bundleID: nil, kind: kind)
        }
    }
}

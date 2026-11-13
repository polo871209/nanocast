import CoreGraphics
import Foundation
import Testing

@testable import Nanocast

@Suite("Window Switcher")
struct WindowSwitchTests {
    static let command: UInt64 = 0x0010_0000
    static let shift: UInt64 = 0x0002_0000
    static let control: UInt64 = 0x0004_0000
    static let option: UInt64 = 0x0008_0000
    static let tab: Int64 = 48
    static let commandTab = WindowSwitchChord.Trigger(keyCode: Int(tab), modifiers: command)

    @Test(arguments: [
        ("Safari", "Inbox", "Safari — Inbox"), ("Preview", "  ", "Preview"), ("Notes", "Notes", "Notes")
    ])
    func aTileReadsAsAppThenTitle(_ app: String, _ title: String, _ expected: String) {
        #expect(Self.entry(0, pid: 1, app: app, title: title).label == expected)
    }

    @Test func recentAppsLeadWithTheirWindowsInSweepOrderAndTheRestFollowByName() {
        #expect(WindowSwitchOrder.sorted(Self.swept, recency: [20, 10]).map(\.handle) == [1, 2, 0, 3, 4])
    }

    @Test func theOrderDoesNotDependOnTheOrderAppsWereSweptIn() {
        #expect(
            WindowSwitchOrder.sorted(Self.swept.reversed(), recency: [20, 10]).map(\.handle)
                == WindowSwitchOrder.sorted(Self.swept, recency: [20, 10]).map(\.handle))
    }

    @Test(arguments: [(false, 2), (true, 2)])
    func theFirstSelectionLeavesTheFrontApp(_ backward: Bool, _ expected: Int) {
        let entries = [Self.entry(0, pid: 1), Self.entry(1, pid: 1), Self.entry(2, pid: 2)]
        #expect(WindowSwitchOrder.initialSelection(in: entries, frontmost: 1, backward: backward) == expected)
    }

    @Test func withOneAppRunningTheFirstSelectionStillMovesOffTheCurrentWindow() {
        let entries = [Self.entry(0, pid: 1), Self.entry(1, pid: 1)]
        #expect(WindowSwitchOrder.initialSelection(in: entries, frontmost: 1, backward: false) == 1)
    }

    @Test func aSingleWindowIsTheOnlyChoice() {
        #expect(WindowSwitchOrder.initialSelection(in: [Self.entry(0, pid: 1)], frontmost: 1, backward: false) == 0)
    }

    @Test func commandTabOpensAndReleasingCommandCommits() {
        var chord = WindowSwitchChord(trigger: Self.commandTab)
        #expect(
            chord.handle(.keyDown(keyCode: Self.tab, flags: Self.command))
                == .init(swallows: true, action: .open(backward: false)))
        #expect(chord.handle(.keyUp) == .init(swallows: true), "the Tab release is swallowed too")
        #expect(
            chord.handle(.flagsChanged(flags: Self.command | Self.shift)) == .init(swallows: false),
            "a modifier change that keeps ⌘ passes through")
        #expect(chord.handle(.flagsChanged(flags: 0)) == .init(swallows: false, action: .commit))
        #expect(!chord.isSwitching)
        #expect(
            chord.handle(.keyDown(keyCode: 0, flags: Self.command)) == .init(swallows: false),
            "after the switch other keys reach the app again")
    }

    @Test func keysStepThroughTheTilesWhileCommandIsHeld() {
        var chord = WindowSwitchChord(trigger: Self.commandTab)
        #expect(
            chord.handle(.keyDown(keyCode: Self.tab, flags: Self.command | Self.shift)).action
                == .open(backward: true))
        #expect(chord.handle(.keyDown(keyCode: Self.tab, flags: Self.command)).action == .step(1))
        #expect(chord.handle(.keyDown(keyCode: Self.tab, flags: Self.command | Self.shift)).action == .step(-1))
        #expect(chord.handle(.keyDown(keyCode: 123, flags: Self.command)).action == .step(-1), "←")
        #expect(chord.handle(.keyDown(keyCode: 124, flags: Self.command)).action == .step(1), "→")
        #expect(
            chord.handle(.keyDown(keyCode: 12, flags: Self.command)) == .init(swallows: true),
            "⌘Q while switching never reaches the front app")
        #expect(chord.handle(.keyDown(keyCode: 36, flags: Self.command)).action == .commit, "Return")
    }

    @Test func escapeCancelsAndTheReleaseAfterItSwitchesNothing() {
        var chord = WindowSwitchChord(trigger: Self.commandTab)
        _ = chord.handle(.keyDown(keyCode: Self.tab, flags: Self.command))
        #expect(chord.handle(.keyDown(keyCode: 53, flags: Self.command)) == .init(swallows: true, action: .cancel))
        #expect(chord.handle(.flagsChanged(flags: 0)) == .init(swallows: false))
    }

    @Test func aSwitchTheCoordinatorEndedCommitsNothingOnRelease() {
        var chord = WindowSwitchChord(trigger: Self.commandTab)
        _ = chord.handle(.keyDown(keyCode: Self.tab, flags: Self.command))
        chord.end()
        #expect(chord.handle(.flagsChanged(flags: 0)).action == nil)
    }

    @Test(arguments: [0, command | control, command | option])
    func otherTabChordsPassThrough(_ flags: UInt64) {
        var chord = WindowSwitchChord(trigger: Self.commandTab)
        #expect(chord.handle(.keyDown(keyCode: Self.tab, flags: flags)) == .init(swallows: false))
    }

    @Test func aRecordedTriggerReplacesCommandTab() {
        var chord = WindowSwitchChord(trigger: .init(keyCode: Int(Self.tab), modifiers: Self.option))
        #expect(chord.handle(.keyDown(keyCode: Self.tab, flags: Self.command)) == .init(swallows: false))
        #expect(chord.handle(.keyDown(keyCode: Self.tab, flags: Self.option)).action == .open(backward: false))
        #expect(chord.handle(.flagsChanged(flags: Self.option | Self.shift)).action == nil, "⇧ keeps the switch")
        #expect(chord.handle(.flagsChanged(flags: 0)).action == .commit)
    }

    @Test func aTriggerWithShiftNeedsShiftAndOpensForward() {
        var chord = WindowSwitchChord(
            trigger: .init(keyCode: Int(Self.tab), modifiers: Self.command | Self.shift))
        #expect(chord.handle(.keyDown(keyCode: Self.tab, flags: Self.command)) == .init(swallows: false))
        #expect(
            chord.handle(.keyDown(keyCode: Self.tab, flags: Self.command | Self.shift)).action
                == .open(backward: false))
        #expect(chord.handle(.flagsChanged(flags: Self.command)).action == nil, "releasing ⇧ alone keeps it")
    }

    @Test func clearingTheTriggerEndsTheSwitchAndOpensNothing() {
        var chord = WindowSwitchChord(trigger: Self.commandTab)
        _ = chord.handle(.keyDown(keyCode: Self.tab, flags: Self.command))
        chord.trigger = nil
        #expect(!chord.isSwitching)
        #expect(chord.handle(.keyDown(keyCode: Self.tab, flags: Self.command)) == .init(swallows: false))
    }

    static let tile = CGSize(width: 100, height: 80)

    @Test func aFewTilesSitOnOneRowAtFullSize() {
        #expect(Self.fit(3, CGSize(width: 1000, height: 1000)) == WindowSwitchGrid(columns: 3, scale: 1))
    }

    @Test func tilesWrapAtTheWidthThatFits() {
        #expect(Self.fit(7, CGSize(width: 350, height: 1000)).columns == 3)
    }

    @Test func overflowingRowsShrinkButNotBelowTheFloor() {
        #expect(Self.fit(30, CGSize(width: 350, height: 300)).scale == 0.5)
    }

    @Test func anEmptySwitcherStillHasAValidGrid() {
        #expect(Self.fit(0, .zero) == WindowSwitchGrid(columns: 1, scale: 1))
    }

    static let onScreen = [
        window(1), window(2), window(3, pid: 8), window(4, layer: 3), window(5, alpha: 0),
        window(6, size: CGSize(width: 2560, height: 30)), window(7, size: .zero)
    ]

    @Test func onlyAVisibleNormalFullSizeWindowTheSweepMissedIsAdded() {
        #expect(WindowSwitchFallbackPolicy.unlisted(Self.onScreen, of: 7, reported: [1]).map(\.id) == [2])
    }

    @Test func anAppWhoseSweepTimedOutStillListsItsOnScreenWindows() {
        #expect(WindowSwitchFallbackPolicy.unlisted(Self.onScreen, of: 7, reported: []).map(\.id) == [1, 2])
    }

    static let meeting = CGPoint(x: 719, y: 267)
    static let lark = [
        window(37293, at: meeting), window(37292, at: meeting, title: "Lark Meetings"),
        window(37313, size: CGSize(width: 513, height: 74))
    ]

    @Test func aWindowSharingAReportedWindowsFrameIsItsTwin() {
        #expect(WindowSwitchFallbackPolicy.unlisted(Self.lark, of: 7, reported: [37292, 37313]).isEmpty)
    }

    @Test func missedTwinsAreListedOnceByTheTitledOne() {
        #expect(WindowSwitchFallbackPolicy.unlisted(Self.lark, of: 7, reported: []).map(\.id) == [37292])
    }

    struct Window: CustomTestStringConvertible, Sendable {
        let testDescription: String
        var standard = false
        var dialog = false
        var minimized = false
        var hidden = false
        var canMinimize = true
        let switchable: Bool
    }

    @Test(arguments: [
        Window(testDescription: "a standard window", standard: true, switchable: true),
        Window(testDescription: "a dialog that can minimize, as Zen reports", dialog: true, switchable: true),
        Window(testDescription: "a sheet that cannot minimize", dialog: true, canMinimize: false, switchable: false),
        Window(
            testDescription: "a hidden app's window that reads as a dialog", dialog: true, hidden: true,
            canMinimize: false, switchable: true),
        Window(testDescription: "a hidden app's window", standard: true, hidden: true, switchable: true),
        Window(testDescription: "a minimized window", standard: true, minimized: true, switchable: false),
        Window(testDescription: "a floating panel", switchable: false)
    ])
    func whichWindowsTheSwitcherOffers(_ window: Window) {
        #expect(
            WindowSwitchEligibility.isSwitchable(
                isStandard: window.standard, isDialog: window.dialog, isMinimized: window.minimized,
                isAppHidden: window.hidden, canMinimize: window.canMinimize) == window.switchable)
    }

    static let swept = [
        entry(0, pid: 10, app: "Zed"), entry(1, pid: 20, app: "Mail"), entry(2, pid: 20, app: "Mail"),
        entry(3, pid: 30, app: "Arc"), entry(4, pid: 40, app: "Books")
    ]

    static func entry(_ handle: Int, pid: Int32, app: String = "App", title: String = "Window") -> WindowSwitchEntry {
        WindowSwitchEntry(
            handle: handle, windowID: UInt32(handle), pid: pid, appName: app, iconURL: nil, iconStamp: 0,
            title: title)
    }

    static func fit(_ count: Int, _ bounds: CGSize) -> WindowSwitchGrid {
        WindowSwitchGrid.fit(count: count, tile: tile, gap: 10, padding: 10, bounds: bounds, minimumScale: 0.5)
    }

    static func window(
        _ id: UInt32, pid: Int32 = 7, layer: Int = 0, alpha: Double = 1,
        size: CGSize = CGSize(width: 800, height: 600), at origin: CGPoint? = nil, title: String = ""
    ) -> ServerWindow {
        ServerWindow(
            id: id, pid: pid, layer: layer, alpha: alpha,
            frame: CGRect(origin: origin ?? CGPoint(x: Int(id) * 10, y: 0), size: size), title: title)
    }
}

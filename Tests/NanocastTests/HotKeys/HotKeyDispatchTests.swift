import Carbon.HIToolbox
import CoreFoundation
import CoreGraphics
import Foundation
import Testing

@testable import Nanocast

@MainActor
struct HotKeyDispatchTests {
    nonisolated static let includesShift = [false, true]

    // MARK: Secure Input equivalents

    @Test(arguments: includesShift)
    func anOrdinaryBindingDispatches(_ includesShift: Bool) throws {
        let fixture = try HyperCommand(includesShift: includesShift)
        try #require(fixture.center.entries[HyperCommand.action.defaultsKey]).tap()
        #expect(fixture.presses == 1)
    }

    @Test(arguments: includesShift)
    func theEquivalentAnswersOnlyToRightControl(_ includesShift: Bool) throws {
        let fixture = try HyperCommand(includesShift: includesShift)
        fixture.enterSecureInput()
        let equivalent = try #require(fixture.center.entries[HyperCommand.equivalentID])

        equivalent.tap(ControlSide.left.flags)
        #expect(fixture.presses == 0)

        equivalent.tap(ControlSide.unknown.flags)
        #expect(fixture.presses == 0)

        equivalent.tap(ControlSide.right.flags)
        #expect(fixture.presses == 1)

        equivalent.tap(ControlSide.both.flags)
        #expect(fixture.presses == 2)
    }

    @Test(arguments: includesShift)
    func aSharedControlCombinationHasOneRegistration(_ includesShift: Bool) throws {
        let fixture = try HyperCommand(includesShift: includesShift)
        fixture.enterSecureInput()
        fixture.manager.setBinding(.combo(fixture.control), for: .togglePalette)
        #expect(fixture.center.entries.values.count { $0.shortcut == fixture.control } == 1)
    }

    @Test(arguments: includesShift)
    func sharedControlCanRouteHyperToTheCommand(_ includesShift: Bool) throws {
        let fixture = try HyperCommand(includesShift: includesShift)
        fixture.enterSecureInput()
        fixture.manager.setBinding(.combo(fixture.control), for: .togglePalette)
        let shared = try #require(fixture.center.entries[HyperCommand.equivalentID])

        shared.tap(ControlSide.left.flags)
        #expect(fixture.paletteToggles == 1)
        #expect(fixture.presses == 0)

        shared.tap(ControlSide.right.flags)
        #expect(fixture.paletteToggles == 1)
        #expect(fixture.presses == 1)
    }

    @Test(arguments: includesShift)
    func recordingClearsAHeldHyperPressRoute(_ includesShift: Bool) throws {
        let fixture = try HyperCommand(includesShift: includesShift)
        fixture.enterSecureInput()
        fixture.manager.setBinding(.combo(fixture.control), for: .togglePalette)
        try #require(fixture.center.entries[HyperCommand.equivalentID]).press(ControlSide.right.flags)
        #expect(fixture.presses == 1)
        fixture.manager.recordingAction = .togglePalette
        fixture.manager.recordingAction = nil
        let resumed = try #require(fixture.center.entries[HyperCommand.equivalentID])
        resumed.tap(ControlSide.left.flags)
        #expect(fixture.presses == 1)
        #expect(fixture.paletteToggles == 1)

        resumed.press(ControlSide.right.flags)
        #expect(fixture.presses == 2)
        #expect(fixture.paletteToggles == 1)
    }

    @Test(arguments: includesShift)
    func leavingSecureInputRestoresTheOrdinaryRegistration(_ includesShift: Bool) throws {
        let fixture = try HyperCommand(includesShift: includesShift)
        fixture.enterSecureInput()
        fixture.manager.setBinding(.combo(fixture.control), for: .togglePalette)
        try #require(fixture.center.entries[HyperCommand.equivalentID]).press(ControlSide.right.flags)
        fixture.manager.setSecureInputEquivalents(includesShift: nil)
        #expect(fixture.center.entries[HyperCommand.equivalentID] == nil)
        #expect(
            fixture.center.entries[HotKeyAction.togglePalette.defaultsKey]?.shortcut == fixture.control)
    }

    @Test(arguments: includesShift)
    func unbindingRemovesTheEquivalentAndKeepsTheOrdinaryRegistration(_ includesShift: Bool) throws {
        let fixture = try HyperCommand(includesShift: includesShift)
        fixture.enterSecureInput()
        fixture.manager.setBinding(.combo(fixture.control), for: .togglePalette)
        fixture.manager.setBinding(nil, for: HyperCommand.action)
        #expect(fixture.center.entries[HyperCommand.equivalentID] == nil)
        #expect(
            fixture.center.entries[HotKeyAction.togglePalette.defaultsKey]?.shortcut == fixture.control)
    }

    @Test(arguments: includesShift)
    func deletingTheOrdinaryBindingKeepsTheHyperEquivalent(_ includesShift: Bool) throws {
        let fixture = try HyperCommand(includesShift: includesShift)
        fixture.enterSecureInput()
        fixture.manager.setBinding(.combo(fixture.control), for: .togglePalette)
        fixture.manager.setBinding(nil, for: .togglePalette)
        #expect(fixture.center.entries[HyperCommand.equivalentID]?.shortcut == fixture.control)
        #expect(fixture.center.entries[HotKeyAction.togglePalette.defaultsKey] == nil)
    }

    @Test(arguments: includesShift)
    func sharedControlCanRouteHyperToThePalette(_ includesShift: Bool) throws {
        let fixture = try HyperCommand(includesShift: includesShift)
        fixture.manager.setBinding(.combo(fixture.control), for: HyperCommand.action)
        fixture.manager.setBinding(.combo(fixture.hyper), for: .togglePalette)
        fixture.enterSecureInput()
        let id = "secureInputEquivalent." + HotKeyAction.togglePalette.defaultsKey
        let shared = try #require(fixture.center.entries[id])

        shared.tap(ControlSide.left.flags)
        #expect(fixture.presses == 1)
        #expect(fixture.paletteToggles == 0)

        shared.tap(ControlSide.right.flags)
        #expect(fixture.presses == 1)
        #expect(fixture.paletteToggles == 1)
    }

    // MARK: Allowance

    nonisolated static let actions: [HotKeyAction] = [
        .command(.clipboardHistory), .customCommand(id: UUID()), .windowCommand(id: .leftHalf),
        .windowLayout(id: UUID()), .windowRoom(id: UUID()), .customWindowSize(id: UUID())
    ]

    @Test func applyingAllowanceUnregistersRefusedActionsAndRestoresThemTogether() throws {
        let scratch = try ScratchDefaults("hotkey-allowance")
        let (manager, center) = Self.manager(on: scratch.defaults)
        let actions = Self.actions
        var refused: Set<HotKeyAction> = []
        manager.allowsAction = { !refused.contains($0) }
        manager.activate()
        for (offset, action) in actions.enumerated() {
            let shortcut = KeyShortcut(carbonKeyCode: kVK_F1 + offset, carbonModifiers: cmdKey)
            manager.setBinding(.combo(shortcut), for: action)
        }
        let registeredIDs = Set(actions.map(\.defaultsKey))
        #expect(Set(center.entries.keys) == registeredIDs)
        refused = Set(actions)
        manager.applyAllowance()
        #expect(center.entries.isEmpty)

        let late = HotKeyAction.customCommand(id: UUID())
        refused.insert(late)
        manager.setBinding(
            .combo(KeyShortcut(carbonKeyCode: kVK_ANSI_Q, carbonModifiers: cmdKey)), for: late)
        #expect(center.entries.isEmpty)
        refused = []
        manager.applyAllowance()
        #expect(Set(center.entries.keys) == registeredIDs.union([late.defaultsKey]))
    }

    @Test func aRefusedActionGetsNoSecureInputEquivalentUntilAllowed() throws {
        let scratch = try ScratchDefaults("hotkey-allowance")
        let (manager, center) = Self.manager(on: scratch.defaults)
        let windowCommand = HotKeyAction.windowCommand(id: .leftHalf)
        var refused: Set<HotKeyAction> = []
        manager.allowsAction = { !refused.contains($0) }
        manager.activate()
        manager.setBinding(.combo(Self.hyper(kVK_ANSI_H, includesShift: false)), for: windowCommand)
        refused = [windowCommand]
        manager.applyAllowance()
        manager.setSecureInputEquivalents(includesShift: false)
        let equivalentID = "secureInputEquivalent." + windowCommand.defaultsKey
        #expect(center.entries[equivalentID] == nil)
        refused = []
        manager.applyAllowance()
        #expect(center.entries[equivalentID] != nil)
    }

    @Test func aLoadedManagerRegistersNothing() throws {
        let scratch = try ScratchDefaults("hotkey-allowance")
        Self.storeBindings(for: Self.actions, in: scratch.defaults)
        let (manager, center) = Self.manager(on: scratch.defaults)
        Self.loadWithNoAuthoredItems(manager)
        #expect(center.entries.isEmpty)
    }

    // MARK: Settings edits in another process

    nonisolated static let combo = KeyShortcut(carbonKeyCode: kVK_ANSI_K, carbonModifiers: cmdKey | optionKey)

    @Test func anEditingRoleNeverRegisters() throws {
        let scratch = try ScratchDefaults("hotkey-cross-process")
        let (editor, center) = Self.manager(on: scratch.defaults)
        editor.setBinding(.combo(Self.combo), for: .customCommand(id: UUID()))
        #expect(center.entries.isEmpty)
    }

    @Test func theMainAppAdoptsABindingStoredElsewhereOnlyOnReload() throws {
        let scratch = try ScratchDefaults("hotkey-cross-process")
        let action = HotKeyAction.customCommand(id: UUID())
        let (editor, _) = Self.manager(on: scratch.defaults)
        editor.setBinding(.combo(Self.combo), for: action)
        let (mainApp, center) = Self.manager(on: scratch.defaults)
        mainApp.activate()
        #expect(center.entries[action.defaultsKey] == nil)
        mainApp.reloadBindings()
        #expect(center.entries[action.defaultsKey] != nil)
    }

    @Test func anEqualReloadChangesNothing() throws {
        let scratch = try ScratchDefaults("hotkey-cross-process")
        let (editor, _) = Self.manager(on: scratch.defaults)
        editor.setBinding(.combo(Self.combo), for: .customCommand(id: UUID()))
        let (mainApp, _) = Self.manager(on: scratch.defaults)
        mainApp.activate()
        mainApp.reloadBindings()
        let revision = mainApp.revision
        mainApp.reloadBindings()
        #expect(mainApp.revision == revision)
    }

    @Test func aBindingRemovedElsewhereUnregistersOnReload() throws {
        let scratch = try ScratchDefaults("hotkey-cross-process")
        let action = HotKeyAction.customCommand(id: UUID())
        let (editor, _) = Self.manager(on: scratch.defaults)
        editor.setBinding(.combo(Self.combo), for: action)
        let (mainApp, center) = Self.manager(on: scratch.defaults)
        mainApp.activate()
        mainApp.reloadBindings()
        editor.setBinding(nil, for: action)
        mainApp.reloadBindings()
        #expect(center.entries[action.defaultsKey] == nil)
    }

    @Test func anEditingRoleSendsItsEditWithoutWritingTheSharedBinding() throws {
        let scratch = try ScratchDefaults("hotkey-cross-process")
        let action = HotKeyAction.customCommand(id: UUID())
        let (editor, _) = Self.manager(on: scratch.defaults)
        var requested: (action: HotKeyAction, binding: HotKeyBinding?)?
        editor.onBindingEdit = { requested = ($0, $1) }
        editor.setBinding(.combo(Self.combo), for: action)
        let edit = try #require(requested)
        #expect(edit.action == action)
        #expect(edit.binding == .combo(Self.combo))
        #expect(scratch.defaults.object(forKey: action.defaultsKey) == nil)
    }

    @Test func removingOneBindingThroughItsOwnerKeepsTheOtherItemsIndex() throws {
        let scratch = try ScratchDefaults("hotkey-cross-process")
        let action = HotKeyAction.customCommand(id: UUID())
        let anotherID = UUID()
        var context = CFMachPortContext()
        let privatePort = CFMachPortCreate(nil, { _, _, _, _ in }, &context, nil)
        let port = try #require(privatePort)
        let modifierTapMonitor = ModifierTapMonitor(
            installer: .init(
                create: { _, _, _ in port }, enable: { _, _ in }))
        let mainApp = HotKeyManager(
            defaults: scratch.defaults, center: FakeHotKeyCenter(), modifierTapMonitor: modifierTapMonitor)
        mainApp.activate()
        let (editor, _) = Self.manager(on: scratch.defaults)
        editor.onBindingEdit = { mainApp.setBinding($1, for: $0) }
        editor.setBinding(.combo(Self.combo), for: action)
        mainApp.setBinding(.doubleTap(.shift), for: .customCommand(id: anotherID))
        editor.reloadBindings()
        editor.setBinding(nil, for: action)
        #expect(mainApp.binding(for: action) == nil)
        #expect(mainApp.boundCustomCommandIDs == [anotherID])
    }

    @Test func recordingInSettingsPausesTheMainAppUntilItEnds() throws {
        let scratch = try ScratchDefaults("hotkey-cross-process")
        let (mainApp, center) = Self.manager(on: scratch.defaults)
        mainApp.activate()
        mainApp.isRecordingInSettings = true
        #expect(center.isPaused)
        mainApp.isRecordingInSettings = false
        #expect(!center.isPaused)
    }

    // MARK: Onboarding's conflicts

    nonisolated static let space = KeyShortcut(carbonKeyCode: kVK_Space, carbonModifiers: cmdKey)

    @Test func aCombinationReservedOutsideNanocastConflictsOnlyWhenExternalOwnersCount() throws {
        let scratch = try ScratchDefaults("hotkey-conflicts")
        let (manager, center) = Self.manager(on: scratch.defaults)
        center.reserved = [Self.space]
        let binding = HotKeyBinding.combo(Self.space)
        #expect(manager.conflictOwner(of: binding, excluding: .togglePalette, includingExternal: true) != nil)
        #expect(manager.conflictOwner(of: binding, excluding: .togglePalette) == nil)
    }

    @Test func aKnownNanocastOwnerTakesPrecedenceOverAReservation() throws {
        let scratch = try ScratchDefaults("hotkey-conflicts")
        let (manager, center) = Self.manager(on: scratch.defaults)
        center.reserved = [Self.space]
        let binding = HotKeyBinding.combo(Self.space)
        manager.setBinding(binding, for: HyperCommand.action)
        let owner = manager.conflictOwner(of: binding, excluding: .togglePalette, includingExternal: true)
        #expect(owner == CommandID.clipboardHistory.name)
    }

    @Test func aClearedCombinationIsFreeAgain() throws {
        let scratch = try ScratchDefaults("hotkey-conflicts")
        let (manager, center) = Self.manager(on: scratch.defaults)
        center.reserved = [Self.space]
        let binding = HotKeyBinding.combo(Self.space)
        manager.setBinding(binding, for: HyperCommand.action)
        manager.setBinding(nil, for: HyperCommand.action)
        center.reserved = []
        #expect(manager.conflictOwner(of: binding, excluding: .togglePalette, includingExternal: true) == nil)
    }

    @Test func onboardingsListenerReportsItsActionUntilCleared() throws {
        let scratch = try ScratchDefaults("hotkey-conflicts")
        let (manager, _) = Self.manager(on: scratch.defaults)
        manager.startListening(for: .togglePalette)
        #expect(manager.recordingAction == .togglePalette)
        manager.recordingAction = nil
        #expect(manager.recordingAction == nil)
    }

    // MARK: Building blocks

    static func manager(on defaults: UserDefaults) -> (HotKeyManager, FakeHotKeyCenter) {
        let center = FakeHotKeyCenter()
        return (HotKeyManager(defaults: defaults, center: center), center)
    }

    static func hyper(_ keyCode: Int, includesShift: Bool) -> KeyShortcut {
        let chord = KeyShortcut.hyperChord(includesShift: includesShift)
        return KeyShortcut(carbonKeyCode: keyCode, carbonModifiers: KeyShortcut.carbonModifiers(from: chord))
    }

    static func storeBindings(for actions: [HotKeyAction], in defaults: UserDefaults) {
        let (editor, _) = manager(on: defaults)
        for (offset, action) in actions.enumerated() {
            editor.setBinding(
                .combo(KeyShortcut(carbonKeyCode: kVK_F1 + offset, carbonModifiers: cmdKey)), for: action)
        }
    }

    static func loadWithNoAuthoredItems(_ manager: HotKeyManager) {
        manager.load(customCommandIDs: [], windowLayoutIDs: [], windowRoomIDs: [], customWindowSizeIDs: [])
    }
}

/// The side bits Quartz sets beside `maskControl`: `NX_DEVICELCTLKEYMASK` and `NX_DEVICERCTLKEYMASK`.
private enum ControlSide: UInt64 {
    case unknown = 0
    case left = 0x1
    case right = 0x2000
    case both = 0x2001

    var flags: UInt64 { CGEventFlags.maskControl.rawValue | rawValue }
}

@MainActor
final class HyperCommand {
    static let action = HotKeyAction.command(.clipboardHistory)
    static let equivalentID = "secureInputEquivalent." + action.defaultsKey

    let includesShift: Bool
    let hyper: KeyShortcut
    let control = KeyShortcut(carbonKeyCode: kVK_ANSI_G, carbonModifiers: controlKey)
    let center: FakeHotKeyCenter
    let manager: HotKeyManager
    private(set) var presses = 0
    private(set) var paletteToggles = 0
    private let scratch: ScratchDefaults

    init(includesShift: Bool) throws {
        self.includesShift = includesShift
        hyper = HotKeyDispatchTests.hyper(kVK_ANSI_G, includesShift: includesShift)
        scratch = try ScratchDefaults("hotkey-dispatch")
        (manager, center) = HotKeyDispatchTests.manager(on: scratch.defaults)
        manager.activate()
        manager.onRunCommand = { [weak self] _ in self?.presses += 1 }
        manager.onTogglePalette = { [weak self] in self?.paletteToggles += 1 }
        manager.setBinding(.combo(hyper), for: Self.action)
    }

    func enterSecureInput() {
        manager.setSecureInputEquivalents(includesShift: includesShift)
    }
}

@MainActor
final class FakeHotKeyCenter: HotKeyRegistering {
    struct Entry {
        let shortcut: KeyShortcut
        let onKeyDown: (UInt64) -> Void
        let onKeyUp: (() -> Void)?

        func press(_ flags: UInt64 = 0) { onKeyDown(flags) }

        func tap(_ flags: UInt64 = 0) {
            onKeyDown(flags)
            onKeyUp?()
        }
    }

    var isPaused = false
    var reserved: Set<KeyShortcut> = []
    private(set) var entries: [String: Entry] = [:]

    func register(
        id: String, shortcut: KeyShortcut, onKeyDown: @escaping (UInt64) -> Void, onKeyUp: (() -> Void)?
    ) {
        entries[id] = Entry(shortcut: shortcut, onKeyDown: onKeyDown, onKeyUp: onKeyUp)
    }

    func unregister(id: String) {
        entries[id] = nil
    }

    func isReservedOutsideApp(_ shortcut: KeyShortcut) -> Bool {
        reserved.contains(shortcut)
    }
}

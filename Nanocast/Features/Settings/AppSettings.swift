import FileIndexing
import SwiftUI

enum PopToRootTimeout: Int, CaseIterable, Identifiable, Sendable {
    case immediately = 0
    case afterFive = 5
    case afterFifteen = 15
    case afterThirty = 30
    case afterSixty = 60
    case afterNinety = 90

    var id: Int { rawValue }

    var title: String {
        self == .immediately
            ? "Immediately" : rawValue == 1 ? "After 1 second" : "After \(rawValue) seconds"
    }

    var interval: TimeInterval { TimeInterval(rawValue) }
}

@MainActor
@Observable
final class AppSettings {
    @ObservationIgnored private let defaults: UserDefaults
    private typealias Key = AppSettingsKey

    var searchScopes: [String] {
        didSet { defaults.set(searchScopes, forKey: Key.searchScopes.rawValue) }
    }

    var launcherShowsSuggestions: Bool {
        didSet {
            defaults.set(launcherShowsSuggestions, forKey: Key.launcherShowsSuggestions.rawValue)
        }
    }

    var rootSearchSensitivity: SearchSensitivity {
        didSet {
            defaults.set(rootSearchSensitivity.rawValue, forKey: Key.rootSearchSensitivity.rawValue)
        }
    }

    var clipboardEnabled: Bool {
        didSet { defaults.set(clipboardEnabled, forKey: Key.clipboardEnabled.rawValue) }
    }

    var clipboardTextSearchEnabled: Bool {
        didSet { defaults.set(clipboardTextSearchEnabled, forKey: Key.clipboardTextSearchEnabled.rawValue) }
    }

    var clipboardRetention: ClipboardRetention {
        didSet {
            defaults.set(clipboardRetention.rawValue, forKey: Key.clipboardRetention.rawValue)
        }
    }

    var clipboardDisabledApps: [String] {
        didSet { defaults.set(clipboardDisabledApps, forKey: Key.clipboardDisabledApps.rawValue) }
    }

    var clipboardDefaultAction: ClipboardDefaultAction {
        didSet {
            defaults.set(
                clipboardDefaultAction.rawValue, forKey: Key.clipboardDefaultAction.rawValue)
        }
    }

    @ObservationIgnored private var storedLaunchAtLogin: Bool?

    var launchAtLogin: Bool {
        get {
            access(keyPath: \.launchAtLogin)
            if let storedLaunchAtLogin { return storedLaunchAtLogin }
            let enabled = LaunchAtLogin.isEnabled
            storedLaunchAtLogin = enabled
            return enabled
        }
        set {
            withMutation(keyPath: \.launchAtLogin) {
                storedLaunchAtLogin = newValue
                LaunchAtLogin.set(newValue)
            }
        }
    }

    var showInMenuBar: Bool {
        didSet { defaults.set(showInMenuBar, forKey: Key.showInMenuBar.rawValue) }
    }

    var automaticallyCheckForUpdates: Bool {
        didSet {
            defaults.set(
                automaticallyCheckForUpdates, forKey: Key.automaticallyCheckForUpdates.rawValue)
        }
    }

    var hyperKey: HyperKeyPhysicalKey {
        didSet { defaults.set(hyperKey.rawValue, forKey: Key.hyperKey.rawValue) }
    }

    var hyperKeyIncludesShift: Bool {
        didSet { defaults.set(hyperKeyIncludesShift, forKey: Key.hyperKeyIncludesShift.rawValue) }
    }

    var hyperKeyQuickPress: HyperKeyQuickPress {
        didSet {
            defaults.set(hyperKeyQuickPress.rawValue, forKey: Key.hyperKeyQuickPress.rawValue)
        }
    }

    var hyperKeySecureInputCompatibility: Bool {
        didSet {
            defaults.set(
                hyperKeySecureInputCompatibility,
                forKey: Key.hyperKeySecureInputCompatibility.rawValue)
        }
    }

    var emojiEnabled: Bool {
        didSet { defaults.set(emojiEnabled, forKey: Key.emojiEnabled.rawValue) }
    }

    var emojiSkinTone: EmojiSkinTone {
        didSet { defaults.set(emojiSkinTone.rawValue, forKey: Key.emojiSkinTone.rawValue) }
    }

    var emojiGridColumns: EmojiGridColumns {
        didSet { defaults.set(emojiGridColumns.rawValue, forKey: Key.emojiGridColumns.rawValue) }
    }

    var popToRootTimeout: PopToRootTimeout {
        didSet { defaults.set(popToRootTimeout.rawValue, forKey: Key.popToRootTimeout.rawValue) }
    }

    var escapeKeyBehavior: EscapeKeyBehavior {
        didSet { defaults.set(escapeKeyBehavior.rawValue, forKey: Key.escapeKeyBehavior.rawValue) }
    }

    var appearance: AppAppearance {
        didSet { defaults.set(appearance.rawValue, forKey: Key.appearance.rawValue) }
    }

    var calcNumberStyle: CalcNumberStyle {
        didSet { defaults.set(calcNumberStyle.rawValue, forKey: Key.calcNumberStyle.rawValue) }
    }

    var interfaceSize: InterfaceSize {
        didSet {
            defaults.set(interfaceSize.rawValue, forKey: Key.interfaceSize.rawValue)
            let shift = Double(
                (oldValue.metrics.size.panelWidth - interfaceSize.metrics.size.panelWidth) / 2)
            if shift != 0 {
                palettePositions = palettePositions.mapValues { offset in
                    offset.count == 2 ? [offset[0] + shift, offset[1]] : offset
                }
            }
        }
    }

    var compactMode: Bool {
        didSet { defaults.set(compactMode, forKey: Key.compactMode.rawValue) }
    }

    var compactBarCommands: [CommandID] {
        didSet { defaults.set(compactBarCommands.map(\.rawValue), forKey: Key.compactBarCommands.rawValue) }
    }

    var openOnCursorScreen: Bool {
        didSet { defaults.set(openOnCursorScreen, forKey: Key.openOnCursorScreen.rawValue) }
    }

    var autoSwitchInputSourceID: String? {
        didSet {
            guard let autoSwitchInputSourceID else {
                defaults.removeObject(forKey: Key.autoSwitchInputSource.rawValue)
                return
            }
            defaults.set(autoSwitchInputSourceID, forKey: Key.autoSwitchInputSource.rawValue)
        }
    }

    var paletteDraggable: Bool {
        didSet { defaults.set(paletteDraggable, forKey: Key.paletteDraggable.rawValue) }
    }

    var animationsEnabled: Bool {
        didSet { defaults.set(animationsEnabled, forKey: Key.animationsEnabled.rawValue) }
    }

    var iconStyle: IconStyle {
        didSet { defaults.set(iconStyle.rawValue, forKey: Key.iconStyle.rawValue) }
    }

    var palettePositions: [String: [Double]] {
        didSet { defaults.set(palettePositions, forKey: Key.palettePosition.rawValue) }
    }

    var paletteExpandedCenterDisplays: Set<String> {
        didSet {
            defaults.set(
                Array(paletteExpandedCenterDisplays),
                forKey: Key.paletteExpandedCenterDisplays.rawValue)
        }
    }

    func palettePosition(on display: String) -> CGPoint? {
        palettePositions[display].flatMap { $0.count == 2 ? CGPoint(x: $0[0], y: $0[1]) : nil }
    }

    func setPalettePosition(_ offset: CGPoint?, on display: String, expandedCenter: Bool) {
        if offset != nil && expandedCenter {
            paletteExpandedCenterDisplays.insert(display)
        } else {
            paletteExpandedCenterDisplays.remove(display)
        }
        guard let offset else {
            palettePositions.removeValue(forKey: display)
            return
        }
        palettePositions[display] = [offset.x, offset.y]
    }

    var fileSearchEnabled: Bool {
        didSet { defaults.set(fileSearchEnabled, forKey: Key.fileSearchEnabled.rawValue) }
    }

    var fileSearchScopes: [String] {
        didSet { defaults.set(fileSearchScopes, forKey: Key.fileSearchScopes.rawValue) }
    }

    var fileSearchIgnorePatterns: [String] {
        didSet {
            defaults.set(fileSearchIgnorePatterns, forKey: Key.fileSearchIgnorePatterns.rawValue)
        }
    }

    var fileSearchRemovedDefaultPatterns: [String] {
        didSet {
            defaults.set(
                fileSearchRemovedDefaultPatterns,
                forKey: Key.fileSearchRemovedDefaultPatterns.rawValue)
        }
    }

    var fileSearchEffectiveIgnorePatterns: [String] {
        FileSearchIgnoreList.patterns(
            added: fileSearchIgnorePatterns, removedDefaults: fileSearchRemovedDefaultPatterns)
    }

    var fileSearchShowInLauncher: Bool {
        didSet {
            defaults.set(fileSearchShowInLauncher, forKey: Key.fileSearchShowInLauncher.rawValue)
        }
    }

    var fileSearchIncludesHiddenFiles: Bool {
        didSet {
            defaults.set(
                fileSearchIncludesHiddenFiles, forKey: Key.fileSearchIncludesHiddenFiles.rawValue)
        }
    }

    var notesEnabled: Bool {
        didSet { defaults.set(notesEnabled, forKey: Key.notesEnabled.rawValue) }
    }

    var notesRendersMarkdown: Bool {
        didSet { defaults.set(notesRendersMarkdown, forKey: Key.notesRendersMarkdown.rawValue) }
    }

    var notesShowsFormattingBar: Bool {
        didSet { defaults.set(notesShowsFormattingBar, forKey: Key.notesShowsFormattingBar.rawValue) }
    }

    var notesShowsInMenuBar: Bool {
        didSet { defaults.set(notesShowsInMenuBar, forKey: Key.notesShowsInMenuBar.rawValue) }
    }

    var notesFolder: String? {
        didSet { defaults.set(notesFolder, forKey: Key.notesFolder.rawValue) }
    }

    var customCommandsEnabled: Bool {
        didSet { defaults.set(customCommandsEnabled, forKey: Key.customCommandsEnabled.rawValue) }
    }

    var customCommandsShowInLauncher: Bool {
        didSet {
            defaults.set(
                customCommandsShowInLauncher, forKey: Key.customCommandsShowInLauncher.rawValue)
        }
    }

    var screenshotSaveFolder: String? {
        didSet { defaults.set(screenshotSaveFolder, forKey: Key.screenshotSaveFolder.rawValue) }
    }

    var screenRecordingSaveFolder: String? {
        didSet { defaults.set(screenRecordingSaveFolder, forKey: Key.screenRecordingSaveFolder.rawValue) }
    }

    var screenRecordingFormat: ScreenRecordingFormat {
        didSet { defaults.set(screenRecordingFormat.rawValue, forKey: Key.screenRecordingFormat.rawValue) }
    }

    var screenRecordingQuality: ScreenRecordingQuality {
        didSet { defaults.set(screenRecordingQuality.rawValue, forKey: Key.screenRecordingQuality.rawValue) }
    }

    var screenRecordingSystemAudio: Bool {
        didSet { defaults.set(screenRecordingSystemAudio, forKey: Key.screenRecordingSystemAudio.rawValue) }
    }

    var screenRecordingMicrophone: Bool {
        didSet { defaults.set(screenRecordingMicrophone, forKey: Key.screenRecordingMicrophone.rawValue) }
    }

    var screenRecordingMicrophoneID: String? {
        didSet { defaults.set(screenRecordingMicrophoneID, forKey: Key.screenRecordingMicrophoneID.rawValue) }
    }

    var screenRecordingShowsClicks: Bool {
        didSet { defaults.set(screenRecordingShowsClicks, forKey: Key.screenRecordingShowsClicks.rawValue) }
    }

    var screenRecordingCamera: Bool {
        didSet { defaults.set(screenRecordingCamera, forKey: Key.screenRecordingCamera.rawValue) }
    }

    var screenRecordingCameraID: String? {
        didSet { defaults.set(screenRecordingCameraID, forKey: Key.screenRecordingCameraID.rawValue) }
    }

    var screenRecordingCameraDiameter: Double? {
        didSet { defaults.set(screenRecordingCameraDiameter, forKey: Key.screenRecordingCameraDiameter.rawValue) }
    }

    var navigationEnabled: Bool {
        didSet { defaults.set(navigationEnabled, forKey: Key.navigationEnabled.rawValue) }
    }

    var menuSearchDisabledApps: [String] {
        didSet { defaults.set(menuSearchDisabledApps, forKey: Key.menuSearchDisabledApps.rawValue) }
    }

    var menuSearchShowsAppleMenu: Bool {
        didSet {
            defaults.set(menuSearchShowsAppleMenu, forKey: Key.menuSearchShowsAppleMenu.rawValue)
        }
    }

    var windowSwitcherExcludedApps: [String] {
        didSet {
            defaults.set(windowSwitcherExcludedApps, forKey: Key.windowSwitcherExcludedApps.rawValue)
        }
    }

    var windowManagementEnabled: Bool {
        didSet {
            defaults.set(windowManagementEnabled, forKey: Key.windowManagementEnabled.rawValue)
        }
    }

    var windowManagementShowInLauncher: Bool {
        didSet {
            defaults.set(
                windowManagementShowInLauncher,
                forKey: Key.windowManagementShowInLauncher.rawValue)
        }
    }

    var windowGap: Int {
        didSet { defaults.set(windowGap, forKey: Key.windowGap.rawValue) }
    }

    var windowLayoutsShowInLauncher: Bool {
        didSet {
            defaults.set(
                windowLayoutsShowInLauncher, forKey: Key.windowLayoutsShowInLauncher.rawValue)
        }
    }

    var windowRoomsShowInLauncher: Bool {
        didSet {
            defaults.set(windowRoomsShowInLauncher, forKey: Key.windowRoomsShowInLauncher.rawValue)
        }
    }

    var windowCycle: WindowCycle {
        didSet { defaults.set(windowCycle.rawValue, forKey: Key.windowCycle.rawValue) }
    }

    var windowWrapsDisplays: Bool {
        didSet { defaults.set(windowWrapsDisplays, forKey: Key.windowWrapsDisplays.rawValue) }
    }

    var windowKeepsProportions: Bool {
        didSet {
            defaults.set(windowKeepsProportions, forKey: Key.windowKeepsProportions.rawValue)
        }
    }

    var settingsFileEnabled: Bool {
        didSet { defaults.set(settingsFileEnabled, forKey: Key.settingsFileEnabled.rawValue) }
    }

    func reload() {
        let stored = AppSettings()
        for key in Key.allCases { adopt(key, from: stored) }
    }

    /// Not in defaults: the login item is the system's, so it is read back rather than told.
    func reloadLaunchAtLogin() {
        let enabled = LaunchAtLogin.isEnabled
        if launchAtLogin != enabled { launchAtLogin = enabled }
    }

    private func adopt(_ key: Key, from stored: AppSettings) {
        switch key {
        case .clipboardEnabled: adopt(\.clipboardEnabled, from: stored)
        case .clipboardTextSearchEnabled: adopt(\.clipboardTextSearchEnabled, from: stored)
        case .clipboardRetention: adopt(\.clipboardRetention, from: stored)
        case .clipboardDefaultAction: adopt(\.clipboardDefaultAction, from: stored)
        case .clipboardDisabledApps: adopt(\.clipboardDisabledApps, from: stored)
        case .hyperKey: adopt(\.hyperKey, from: stored)
        case .hyperKeyIncludesShift: adopt(\.hyperKeyIncludesShift, from: stored)
        case .hyperKeyQuickPress: adopt(\.hyperKeyQuickPress, from: stored)
        case .hyperKeySecureInputCompatibility: adopt(\.hyperKeySecureInputCompatibility, from: stored)
        case .emojiEnabled: adopt(\.emojiEnabled, from: stored)
        case .emojiSkinTone: adopt(\.emojiSkinTone, from: stored)
        case .emojiGridColumns: adopt(\.emojiGridColumns, from: stored)
        case .showInMenuBar: adopt(\.showInMenuBar, from: stored)
        case .automaticallyCheckForUpdates: adopt(\.automaticallyCheckForUpdates, from: stored)
        case .popToRootTimeout: adopt(\.popToRootTimeout, from: stored)
        case .escapeKeyBehavior: adopt(\.escapeKeyBehavior, from: stored)
        case .appearance: adopt(\.appearance, from: stored)
        case .calcNumberStyle: adopt(\.calcNumberStyle, from: stored)
        case .interfaceSize: adopt(\.interfaceSize, from: stored)
        case .compactMode: adopt(\.compactMode, from: stored)
        case .compactBarCommands: adopt(\.compactBarCommands, from: stored)
        case .searchScopes: adopt(\.searchScopes, from: stored)
        case .launcherShowsSuggestions: adopt(\.launcherShowsSuggestions, from: stored)
        case .rootSearchSensitivity: adopt(\.rootSearchSensitivity, from: stored)
        case .openOnCursorScreen: adopt(\.openOnCursorScreen, from: stored)
        case .autoSwitchInputSource: adopt(\.autoSwitchInputSourceID, from: stored)
        case .paletteDraggable: adopt(\.paletteDraggable, from: stored)
        case .animationsEnabled: adopt(\.animationsEnabled, from: stored)
        case .iconStyle: adopt(\.iconStyle, from: stored)
        case .palettePosition: adopt(\.palettePositions, from: stored)
        case .paletteExpandedCenterDisplays: adopt(\.paletteExpandedCenterDisplays, from: stored)
        case .fileSearchEnabled: adopt(\.fileSearchEnabled, from: stored)
        case .fileSearchScopes: adopt(\.fileSearchScopes, from: stored)
        case .fileSearchIgnorePatterns: adopt(\.fileSearchIgnorePatterns, from: stored)
        case .fileSearchRemovedDefaultPatterns: adopt(\.fileSearchRemovedDefaultPatterns, from: stored)
        case .fileSearchShowInLauncher: adopt(\.fileSearchShowInLauncher, from: stored)
        case .fileSearchIncludesHiddenFiles: adopt(\.fileSearchIncludesHiddenFiles, from: stored)
        case .notesEnabled: adopt(\.notesEnabled, from: stored)
        case .notesRendersMarkdown: adopt(\.notesRendersMarkdown, from: stored)
        case .notesShowsFormattingBar: adopt(\.notesShowsFormattingBar, from: stored)
        case .notesShowsInMenuBar: adopt(\.notesShowsInMenuBar, from: stored)
        case .notesFolder: adopt(\.notesFolder, from: stored)
        case .customCommandsEnabled: adopt(\.customCommandsEnabled, from: stored)
        case .customCommandsShowInLauncher: adopt(\.customCommandsShowInLauncher, from: stored)
        case .screenshotSaveFolder: adopt(\.screenshotSaveFolder, from: stored)
        case .screenRecordingSaveFolder: adopt(\.screenRecordingSaveFolder, from: stored)
        case .screenRecordingFormat: adopt(\.screenRecordingFormat, from: stored)
        case .screenRecordingQuality: adopt(\.screenRecordingQuality, from: stored)
        case .screenRecordingSystemAudio: adopt(\.screenRecordingSystemAudio, from: stored)
        case .screenRecordingMicrophone: adopt(\.screenRecordingMicrophone, from: stored)
        case .screenRecordingMicrophoneID: adopt(\.screenRecordingMicrophoneID, from: stored)
        case .screenRecordingShowsClicks: adopt(\.screenRecordingShowsClicks, from: stored)
        case .screenRecordingCamera: adopt(\.screenRecordingCamera, from: stored)
        case .screenRecordingCameraID: adopt(\.screenRecordingCameraID, from: stored)
        case .screenRecordingCameraDiameter: adopt(\.screenRecordingCameraDiameter, from: stored)
        case .navigationEnabled: adopt(\.navigationEnabled, from: stored)
        case .menuSearchDisabledApps: adopt(\.menuSearchDisabledApps, from: stored)
        case .menuSearchShowsAppleMenu: adopt(\.menuSearchShowsAppleMenu, from: stored)
        case .windowSwitcherExcludedApps: adopt(\.windowSwitcherExcludedApps, from: stored)
        case .windowManagementEnabled: adopt(\.windowManagementEnabled, from: stored)
        case .windowManagementShowInLauncher: adopt(\.windowManagementShowInLauncher, from: stored)
        case .windowGap: adopt(\.windowGap, from: stored)
        case .windowCycle: adopt(\.windowCycle, from: stored)
        case .windowWrapsDisplays: adopt(\.windowWrapsDisplays, from: stored)
        case .windowKeepsProportions: adopt(\.windowKeepsProportions, from: stored)
        case .windowLayoutsShowInLauncher: adopt(\.windowLayoutsShowInLauncher, from: stored)
        case .windowRoomsShowInLauncher: adopt(\.windowRoomsShowInLauncher, from: stored)
        case .settingsFileEnabled: adopt(\.settingsFileEnabled, from: stored)
        }
    }

    private func adopt<Value: Equatable>(
        _ property: ReferenceWritableKeyPath<AppSettings, Value>, from stored: AppSettings
    ) {
        let value = stored[keyPath: property]
        if self[keyPath: property] != value { self[keyPath: property] = value }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        clipboardEnabled =
            defaults.object(forKey: Key.clipboardEnabled.rawValue) == nil
            || defaults.bool(forKey: Key.clipboardEnabled.rawValue)
        clipboardTextSearchEnabled = defaults.bool(forKey: Key.clipboardTextSearchEnabled.rawValue)
        clipboardRetention =
            ClipboardRetention(rawValue: defaults.integer(forKey: Key.clipboardRetention.rawValue))
            ?? .threeMonths
        clipboardDisabledApps =
            defaults.stringArray(forKey: Key.clipboardDisabledApps.rawValue)
            ?? ["com.apple.keychainaccess", "com.apple.Passwords"]
        clipboardDefaultAction =
            defaults.string(forKey: Key.clipboardDefaultAction.rawValue)
            .flatMap(ClipboardDefaultAction.init) ?? .paste
        showInMenuBar =
            defaults.object(forKey: Key.showInMenuBar.rawValue) == nil
            || defaults.bool(forKey: Key.showInMenuBar.rawValue)
        automaticallyCheckForUpdates =
            defaults.object(forKey: Key.automaticallyCheckForUpdates.rawValue) == nil
            || defaults.bool(forKey: Key.automaticallyCheckForUpdates.rawValue)
        hyperKey =
            defaults.string(forKey: Key.hyperKey.rawValue).flatMap(HyperKeyPhysicalKey.init)
            ?? .none
        hyperKeyIncludesShift =
            defaults.object(forKey: Key.hyperKeyIncludesShift.rawValue) == nil
            || defaults.bool(forKey: Key.hyperKeyIncludesShift.rawValue)
        hyperKeyQuickPress =
            defaults.string(forKey: Key.hyperKeyQuickPress.rawValue)
            .flatMap(HyperKeyQuickPress.init)
            ?? .none
        hyperKeySecureInputCompatibility = defaults.bool(
            forKey: Key.hyperKeySecureInputCompatibility.rawValue)
        emojiEnabled =
            defaults.object(forKey: Key.emojiEnabled.rawValue) == nil
            || defaults.bool(forKey: Key.emojiEnabled.rawValue)
        emojiSkinTone =
            defaults.string(forKey: Key.emojiSkinTone.rawValue).flatMap(EmojiSkinTone.init) ?? .none
        emojiGridColumns =
            EmojiGridColumns(rawValue: defaults.integer(forKey: Key.emojiGridColumns.rawValue))
            ?? .default
        popToRootTimeout =
            PopToRootTimeout(rawValue: defaults.integer(forKey: Key.popToRootTimeout.rawValue))
            ?? .immediately
        escapeKeyBehavior =
            defaults.string(forKey: Key.escapeKeyBehavior.rawValue).flatMap(EscapeKeyBehavior.init)
            ?? .navigateBackOrClose
        appearance =
            defaults.string(forKey: Key.appearance.rawValue).flatMap(AppAppearance.init) ?? .system
        calcNumberStyle =
            defaults.string(forKey: Key.calcNumberStyle.rawValue).flatMap(CalcNumberStyle.init)
            ?? .system
        interfaceSize =
            defaults.string(forKey: Key.interfaceSize.rawValue).flatMap(InterfaceSize.init)
            ?? .standard
        compactMode =
            defaults.object(forKey: Key.compactMode.rawValue) == nil
            || defaults.bool(forKey: Key.compactMode.rawValue)
        compactBarCommands =
            defaults.stringArray(forKey: Key.compactBarCommands.rawValue)
            .flatMap(CommandID.compactBarCommands(from:)) ?? CommandID.defaultCompactBarCommands
        searchScopes =
            defaults.stringArray(forKey: Key.searchScopes.rawValue) ?? SearchScopes.defaults
        launcherShowsSuggestions =
            defaults.object(forKey: Key.launcherShowsSuggestions.rawValue) == nil
            || defaults.bool(forKey: Key.launcherShowsSuggestions.rawValue)
        rootSearchSensitivity =
            defaults.string(forKey: Key.rootSearchSensitivity.rawValue)
            .flatMap(SearchSensitivity.init) ?? .default
        openOnCursorScreen =
            defaults.object(forKey: Key.openOnCursorScreen.rawValue) == nil
            || defaults.bool(forKey: Key.openOnCursorScreen.rawValue)
        autoSwitchInputSourceID = defaults.string(forKey: Key.autoSwitchInputSource.rawValue)
        paletteDraggable = defaults.bool(forKey: Key.paletteDraggable.rawValue)
        animationsEnabled =
            defaults.object(forKey: Key.animationsEnabled.rawValue) == nil
            || defaults.bool(forKey: Key.animationsEnabled.rawValue)
        iconStyle = defaults.string(forKey: Key.iconStyle.rawValue).flatMap(IconStyle.init) ?? .system
        palettePositions =
            defaults.dictionary(forKey: Key.palettePosition.rawValue)
            as? [String: [Double]] ?? [:]
        paletteExpandedCenterDisplays =
            Set(defaults.stringArray(forKey: Key.paletteExpandedCenterDisplays.rawValue) ?? [])
        fileSearchEnabled = defaults.bool(forKey: Key.fileSearchEnabled.rawValue)
        // Unset seeds home; a stored empty array is a cleared list that searches nothing.
        fileSearchScopes =
            defaults.stringArray(forKey: Key.fileSearchScopes.rawValue)
            ?? FileSearchScope.defaultScopes
        fileSearchIgnorePatterns =
            defaults.stringArray(forKey: Key.fileSearchIgnorePatterns.rawValue) ?? []
        fileSearchRemovedDefaultPatterns =
            defaults.stringArray(forKey: Key.fileSearchRemovedDefaultPatterns.rawValue) ?? []
        fileSearchShowInLauncher = defaults.bool(forKey: Key.fileSearchShowInLauncher.rawValue)
        fileSearchIncludesHiddenFiles = defaults.bool(
            forKey: Key.fileSearchIncludesHiddenFiles.rawValue)
        notesEnabled = defaults.bool(forKey: Key.notesEnabled.rawValue)
        notesRendersMarkdown =
            defaults.object(forKey: Key.notesRendersMarkdown.rawValue) == nil
            || defaults.bool(forKey: Key.notesRendersMarkdown.rawValue)
        notesShowsFormattingBar =
            defaults.object(forKey: Key.notesShowsFormattingBar.rawValue) == nil
            || defaults.bool(forKey: Key.notesShowsFormattingBar.rawValue)
        notesShowsInMenuBar = defaults.bool(forKey: Key.notesShowsInMenuBar.rawValue)
        notesFolder = defaults.string(forKey: Key.notesFolder.rawValue)
        customCommandsEnabled = defaults.bool(forKey: Key.customCommandsEnabled.rawValue)
        customCommandsShowInLauncher =
            defaults.object(forKey: Key.customCommandsShowInLauncher.rawValue) == nil
            || defaults.bool(forKey: Key.customCommandsShowInLauncher.rawValue)
        screenshotSaveFolder = defaults.string(forKey: Key.screenshotSaveFolder.rawValue)
        screenRecordingSaveFolder = defaults.string(forKey: Key.screenRecordingSaveFolder.rawValue)
        screenRecordingFormat =
            defaults.string(forKey: Key.screenRecordingFormat.rawValue).flatMap(ScreenRecordingFormat.init) ?? .mov
        screenRecordingQuality =
            defaults.string(forKey: Key.screenRecordingQuality.rawValue).flatMap(ScreenRecordingQuality.init)
            ?? .fullHD
        screenRecordingSystemAudio = defaults.bool(forKey: Key.screenRecordingSystemAudio.rawValue)
        screenRecordingMicrophone = defaults.bool(forKey: Key.screenRecordingMicrophone.rawValue)
        screenRecordingMicrophoneID = defaults.string(forKey: Key.screenRecordingMicrophoneID.rawValue)
        screenRecordingShowsClicks = defaults.bool(forKey: Key.screenRecordingShowsClicks.rawValue)
        screenRecordingCamera = defaults.bool(forKey: Key.screenRecordingCamera.rawValue)
        screenRecordingCameraID = defaults.string(forKey: Key.screenRecordingCameraID.rawValue)
        screenRecordingCameraDiameter = defaults.object(forKey: Key.screenRecordingCameraDiameter.rawValue) as? Double
        navigationEnabled = defaults.bool(forKey: Key.navigationEnabled.rawValue)
        menuSearchDisabledApps =
            defaults.stringArray(forKey: Key.menuSearchDisabledApps.rawValue) ?? []
        menuSearchShowsAppleMenu = defaults.bool(forKey: Key.menuSearchShowsAppleMenu.rawValue)
        windowSwitcherExcludedApps =
            defaults.stringArray(forKey: Key.windowSwitcherExcludedApps.rawValue) ?? []
        windowManagementEnabled = defaults.bool(forKey: Key.windowManagementEnabled.rawValue)
        windowManagementShowInLauncher =
            defaults.object(forKey: Key.windowManagementShowInLauncher.rawValue) == nil
            || defaults.bool(forKey: Key.windowManagementShowInLauncher.rawValue)
        windowGap = defaults.integer(forKey: Key.windowGap.rawValue)
        windowCycle =
            defaults.string(forKey: Key.windowCycle.rawValue).flatMap(WindowCycle.init) ?? .off
        windowWrapsDisplays =
            defaults.object(forKey: Key.windowWrapsDisplays.rawValue) == nil
            || defaults.bool(forKey: Key.windowWrapsDisplays.rawValue)
        windowKeepsProportions =
            defaults.object(forKey: Key.windowKeepsProportions.rawValue) == nil
            || defaults.bool(forKey: Key.windowKeepsProportions.rawValue)
        windowLayoutsShowInLauncher =
            defaults.object(forKey: Key.windowLayoutsShowInLauncher.rawValue) == nil
            || defaults.bool(forKey: Key.windowLayoutsShowInLauncher.rawValue)
        windowRoomsShowInLauncher =
            defaults.object(forKey: Key.windowRoomsShowInLauncher.rawValue) == nil
            || defaults.bool(forKey: Key.windowRoomsShowInLauncher.rawValue)
        settingsFileEnabled =
            defaults.object(forKey: Key.settingsFileEnabled.rawValue) == nil
            || defaults.bool(forKey: Key.settingsFileEnabled.rawValue)
    }
}

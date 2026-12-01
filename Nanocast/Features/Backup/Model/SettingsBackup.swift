import Foundation

struct SettingsBackup: Codable {

    var settings: SettingsData?
    var hotkeys: HotkeyBackup?
    var customCommands: [CustomCommand]?
    var windowLayouts: [WindowLayout]?
    var windowRooms: [Room]?
    var customWindowSizes: [CustomWindowSize]?
    var favoriteApps: [String]?
    var hiddenLauncherItems: [String]?
    var hiddenLauncherKinds: [String]?
    var launcherAliases: [String: String]?
    var pinnedEmoji: [String]?

    struct SettingsData: Codable {
        var clipboardEnabled: Bool?
        var clipboardRetentionDays: Int?
        var clipboardDefaultAction: String?
        var clipboardDisabledApps: [String]?
        var launchAtLogin: Bool?
        var hyperKey: String?
        var hyperKeyIncludesShift: Bool?
        var hyperKeyQuickPress: String?
        var hyperKeySecureInputCompatibility: Bool?
        var emojiEnabled: Bool?
        var emojiSkinTone: String?
        var emojiGridColumns: Int?
        var showInMenuBar: Bool?
        var automaticallyCheckForUpdates: Bool?
        var popToRootSeconds: Int?
        var escapeKeyBehavior: String?
        var appearance: String?
        var calcNumberStyle: String?
        var interfaceSize: String?
        var compactMode: Bool?
        var compactBarCommands: [String]?
        var searchScopes: [String]?
        var launcherShowsSuggestions: Bool?
        var rootSearchSensitivity: String?
        var openOnCursorScreen: Bool?
        var paletteDraggable: Bool?
        var animationsEnabled: Bool?
        var iconStyle: String?
        var fileSearchEnabled: Bool?
        var fileSearchScopes: [String]?
        var fileSearchIgnorePatterns: [String]?
        var fileSearchRemovedDefaultPatterns: [String]?
        var fileSearchShowInLauncher: Bool?
        var fileSearchIncludesHiddenFiles: Bool?
        var notesEnabled: Bool?
        var notesRendersMarkdown: Bool?
        var notesShowsFormattingBar: Bool?
        var notesShowsInMenuBar: Bool?
        var customCommandsEnabled: Bool?
        var customCommandsShowInLauncher: Bool?
        var screenRecordingFormat: String?
        var screenRecordingQuality: String?
        var screenRecordingSystemAudio: Bool?
        var screenRecordingMicrophone: Bool?
        var screenRecordingShowsClicks: Bool?
        var screenRecordingCamera: Bool?
        var navigationEnabled: Bool?
        var menuSearchDisabledApps: [String]?
        var menuSearchShowsAppleMenu: Bool?
        var windowSwitcherExcludedApps: [String]?
        var windowManagementEnabled: Bool?
        var windowManagementShowInLauncher: Bool?
        var windowGap: Int?
        var windowCycle: String?
        var windowWrapsDisplays: Bool?
        var windowKeepsProportions: Bool?
        var windowLayoutsShowInLauncher: Bool?
        var windowRoomsShowInLauncher: Bool?
    }

    struct HotkeyBackup: Codable {
        var togglePalette: HotKeyBinding?
        var commands: [String: HotKeyBinding]?
        var apps: [String: HotKeyBinding]?
        var panes: [String: HotKeyBinding]?
        var customCommands: [String: HotKeyBinding]?
        var systemActions: [String: HotKeyBinding]?
        var windowCommands: [String: HotKeyBinding]?
        var windowLayouts: [String: HotKeyBinding]?
        var windowRooms: [String: HotKeyBinding]?
        var customWindowSizes: [String: HotKeyBinding]?
    }

    struct ApplySummary {
        var settingsFields = 0
        var hotkeys = 0
        var conflicts: [BackupReport.Skipped] = []
        var missingTargets = 0
        var setup: Set<SetupFeature> = []
        var favorites = 0
        var hiddenItems = 0
        var aliases = 0
        var pinnedEmoji = 0
        var customCommands = 0
        var windowLayouts = 0
        var windowRooms = 0
        var customWindowSizes = 0
    }
}

extension SettingsBackup {
    /// Settings & Shortcuts last: its favorites and aliases may name an item another slice brings.
    static let sliceCategories: [BackupCategory] = [.customCommands, .windowManagement, .configuration]

    /// Sliced again on read: a crafted file may carry another category's fields, such as commands.
    static func read(_ category: BackupCategory, from bundle: BackupBundle) -> SettingsBackup? {
        guard let data = try? Data(contentsOf: bundle.location(of: category)),
            let backup = try? SettingsBackup(json: data)
        else { return nil }
        return backup.slice(for: category)
    }

    func slice(for category: BackupCategory) -> SettingsBackup? {
        var part = SettingsBackup()
        switch category {
        case .configuration:
            part.settings = settings
            part.hotkeys = hotkeys
            part.hotkeys?.customCommands = nil
            part.hotkeys?.windowLayouts = nil
            part.hotkeys?.windowRooms = nil
            part.hotkeys?.customWindowSizes = nil
            part.favoriteApps = favoriteApps
            part.hiddenLauncherItems = hiddenLauncherItems
            part.hiddenLauncherKinds = hiddenLauncherKinds
            part.launcherAliases = launcherAliases
            part.pinnedEmoji = pinnedEmoji
        case .customCommands:
            part.customCommands = customCommands
            part.hotkeys = HotkeyBackup(customCommands: hotkeys?.customCommands)
        case .windowManagement:
            part.windowLayouts = windowLayouts
            part.windowRooms = windowRooms
            part.customWindowSizes = customWindowSizes
            part.hotkeys = HotkeyBackup(
                windowLayouts: hotkeys?.windowLayouts, windowRooms: hotkeys?.windowRooms,
                customWindowSizes: hotkeys?.customWindowSizes)
        case .clipboard, .notes, .learning:
            return nil
        }
        return part
    }

    var contentCount: Int {
        [customCommands?.count, windowLayouts?.count, windowRooms?.count, customWindowSizes?.count]
            .reduce(0) { $0 + ($1 ?? 0) }
    }
}

extension SettingsBackup {
    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }

    init(json: Data) throws {
        self = try JSONDecoder().decode(SettingsBackup.self, from: json)
    }
}

struct BackupReport: Codable, Sendable, Equatable {
    let message: String
    struct Skipped: Codable, Sendable, Equatable {
        let reason: String
        var destination: SetupFeature?
    }

    var skipped: [Skipped] = []
    var setup: Set<SetupFeature> = []
}

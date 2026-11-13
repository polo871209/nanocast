import Foundation

/// An imported item can suggest setup, but it can never authorize a feature.
enum SetupFeature: Hashable, Codable, Sendable {
    case pane(SettingsTab)
    case customCommands
    case hyperKey
    case modifierShortcuts

    static func owner(of action: HotKeyAction) -> Self? {
        switch action {
        case .command(let command):
            if command.owner == .commands { return .customCommands }
            return .pane(command.owner ?? .commands)
        case .windowCommand, .windowLayout, .windowRoom, .customWindowSize:
            return .pane(.windowManagement)
        case .customCommand: return .customCommands
        case .app: return .pane(.applications)
        case .settingsPane: return .pane(.systemSettings)
        case .systemAction: return .pane(.systemActions)
        case .windowSwitcher: return .pane(.navigation)
        case .togglePalette: return nil
        }
    }

    @MainActor
    func needsSetup(settings: AppSettings, visibility: VisibilityStore) -> Bool {
        switch self {
        case .customCommands: !settings.customCommandsEnabled
        case .hyperKey: settings.hyperKey == .none
        case .modifierShortcuts: false
        case .pane(.applications): !visibility.isKindEnabled(.application)
        case .pane(.systemSettings): !visibility.isKindEnabled(.systemSettings)
        case .pane(.systemActions): !visibility.isKindEnabled(.systemAction)
        case .pane(.commands): !visibility.isKindEnabled(.command)
        case .pane(.notes): !settings.notesEnabled
        case .pane(.fileSearch): !settings.fileSearchEnabled
        case .pane(.windowManagement): !settings.windowManagementEnabled
        case .pane(.clipboard): !settings.clipboardEnabled
        case .pane(.emoji): !settings.emojiEnabled
        case .pane(.navigation): !settings.navigationEnabled
        case .pane: false
        }
    }

    @MainActor
    func needsReview(
        settings: AppSettings, visibility: VisibilityStore, hasAppControl: Bool,
        fileIndex: FileIndexer.Status, hyperKey: HyperKeyManager.Status, modifierTapsNeedAccessibility: Bool
    ) -> Bool {
        if needsSetup(settings: settings, visibility: visibility) { return true }
        switch self {
        case .pane(.fileSearch): return fileIndex == .needsAccess || !settings.fileSearchShowInLauncher
        case .pane(.windowManagement): return !hasAppControl
        case .hyperKey: return hyperKey != .active
        case .modifierShortcuts: return modifierTapsNeedAccessibility
        default: return false
        }
    }

    var title: String {
        switch self {
        case .pane(let tab): tab.title
        case .hyperKey: SettingsAnchor.generalHyperKey.title
        case .modifierShortcuts: "Modifier-only shortcuts"
        case .customCommands: SettingsAnchor.commandsCustomCommands.title
        }
    }

    var destination: (SettingsTab, SettingsTarget?) {
        switch self {
        case .pane(let tab): (tab, nil)
        case .hyperKey: (.general, .section(.generalHyperKey))
        case .modifierShortcuts: (.permissions, .section(.permissionsAccessibility))
        case .customCommands: (.commands, .section(.commandsCustomCommands))
        }
    }
}

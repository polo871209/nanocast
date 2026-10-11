import Foundation

/// What only the main app knows, mirrored into Settings' process for its panes to show.
struct MainAppStatus: Codable, Equatable, Sendable {
    struct HyperKey: Codable, Equatable, Sendable {
        var status: HyperKeyManager.Status = .off
        var route: HyperKeyRoute?
        /// Read on demand, as the main app's own pane did: a takeover leaves nothing to observe.
        var takeover: HyperKeyDiagnostics.Takeover?
        var diagnostics: HyperKeyDiagnostics?
    }

    struct Updates: Codable, Equatable, Sendable {
        var updatesItself = false
        var isChecking = false
        var lastCheckedAt: Date?
        var availableVersion: String?
    }

    var hiddenCommands: Set<CommandID> = []
    var unlistedCommands: Set<CommandID> = []
    var launcherRankingIsEmpty = true
    var hyperKey = HyperKey()
    var modifierTapsNeedAccessibility = false
    var fileIndex: FileIndexer.Status = .off
    var updates = Updates()
}

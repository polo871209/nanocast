import AppKit
import UniformTypeIdentifiers

extension UTType {
    static let nanocastBackup = UTType(exportedAs: "com.nanocast.backup")
}

@MainActor
enum BackupActions {
    struct RaycastOutcome {
        var summary: SettingsBackup.ApplySummary
        var clipboardImported: Int
        var missingImages: Int
    }

    /// The shared save panel; an accessory app must activate first or it opens behind.
    static func chooseSaveLocation(named base: String, type: UTType = .json) -> URL? {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [type]
        let ext = type.preferredFilenameExtension ?? "json"
        panel.nameFieldStringValue = "\(base)-\(dateStamp()).\(ext)"
        panel.canCreateDirectories = true
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK else { return nil }
        return panel.url
    }

    static func chooseBackupFile() -> URL? { chooseFile(ofType: .nanocastBackup) }

    private static func chooseFile(ofType type: UTType) -> URL? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [type]
        panel.allowsMultipleSelection = false
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK else { return nil }
        return panel.url
    }

    static func exportBackup(
        core: AppCore, categories: Set<BackupCategory>, to destination: URL
    ) async throws -> BackupComposer.Result {
        let plan = BackupComposer.plan(categories, from: core)
        return try await Task.detached(priority: .userInitiated) {
            let staging = try BackupStaging()
            defer { staging.discard() }
            let result = try BackupComposer.write(plan, into: staging.bundle)
            try BackupArchive.seal(directory: staging.root, into: destination)
            return result
        }.value
    }

    static func openBackup(at file: URL, id: UUID = UUID()) async throws -> (BackupStaging, BackupPreview) {
        try await Task.detached(priority: .userInitiated) {
            let staging = try BackupStaging()
            do {
                try BackupArchive.open(file: file, into: staging.root)
                let bundle = staging.bundle
                let manifest = try bundle.readManifest()
                let commands =
                    manifest.categories.contains(.customCommands)
                    ? SettingsBackup.read(.customCommands, from: bundle) : nil
                let preview = BackupPreview(
                    id: id, manifest: manifest, customCommands: commands?.customCommands?.count ?? 0,
                    globalShortcuts: commands?.hotkeys?.customCommands?.count ?? 0)
                return (staging, preview)
            } catch {
                staging.discard()
                throw error
            }
        }.value
    }

    static func runExportCommand(core: AppCore) async {
        guard let destination = chooseSaveLocation(named: "Nanocast", type: .nanocastBackup) else { return }
        do {
            let result = try await exportBackup(core: core, categories: BackupCategory.all, to: destination)
            await present(
                core: core, title: "Backup Exported", message: exportText(result),
                symbol: exportSymbol, tone: .success)
        } catch is CancellationError {
        } catch {
            await present(
                core: core, title: "Export Failed",
                message: error.localizedDescription, symbol: exportSymbol)
        }
    }

    static func runImportCommand(core: AppCore) async {
        guard let file = chooseBackupFile() else { return }
        do {
            let (staging, preview) = try await openBackup(at: file)
            defer { staging.discard() }
            guard
                await confirmExecutableImport(
                    core: core, commands: preview.customCommands, shortcuts: preview.globalShortcuts)
            else { return }
            let summary = await BackupApplier.apply(
                preview.manifest.categories, from: staging.bundle, to: core)
            await present(
                core: core, title: "Backup Imported",
                message: summaryText(summary), symbol: importSymbol, tone: .success)
        } catch {
            await present(
                core: core, title: "Import Failed",
                message: error.localizedDescription, symbol: importSymbol)
        }
    }

    static func importRaycast(
        core: AppCore, file: URL, passphrase: String, options: RaycastImportOptions = .all
    ) async throws -> RaycastOutcome {
        let result = try await Task.detached(priority: .userInitiated) {
            try autoreleasepool {
                try RaycastImportReader.read(file: file, passphrase: passphrase).selecting(options)
            }
        }.value
        var summary = SettingsBackup.ApplySummary()
        result.backup.apply(to: core, into: &summary)
        let imported =
            result.clipboard.isEmpty
            ? 0 : core.clipboardStore.importEntries(result.clipboard)
        return RaycastOutcome(
            summary: summary,
            clipboardImported: imported,
            missingImages: result.missingImages)
    }

    static let raycastBundleIDPrefix = "com.raycast"

    static func isRaycastBundleID(_ id: String) -> Bool { id.hasPrefix(raycastBundleIDPrefix) }

    static func quitRaycast() {
        for app in NSWorkspace.shared.runningApplications
        where app.bundleIdentifier.map(isRaycastBundleID) == true
            && app.activationPolicy != .prohibited
        {
            app.terminate()
        }
    }

    static func pickRaycastFile() -> URL? {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        NSApp.activate(ignoringOtherApps: true)
        return panel.runModal() == .OK ? panel.url : nil
    }

    static func isRaycastExport(_ file: URL) -> Bool {
        guard let raw = try? Data(contentsOf: file, options: .mappedIfSafe) else { return false }
        return RaycastDecoder.isExport(raw)
    }

    static func summaryText(_ summary: BackupApplier.Summary) -> String {
        var parts: [String] = []
        if let settings = summary.settings, let applied = appliedText(settings) {
            parts.append(applied)
        }
        var imported: [String] = []
        if summary.clipboard > 0 { imported.append(counted(summary.clipboard, "clip", "clips")) }
        if summary.notes > 0 { imported.append(counted(summary.notes, "note", "notes")) }
        if summary.learning > 0 {
            imported.append(counted(summary.learning, "learning record", "learning records"))
        }
        if !imported.isEmpty {
            parts.append("Imported \(imported.formatted(.list(type: .and))).")
        }
        return parts.isEmpty ? nothingImportedText : parts.joined(separator: " ")
    }

    static func exportText(_ result: BackupComposer.Result) -> String {
        let labels = BackupCategory.ordered(result.manifest.categories).map(\.descriptor.label)
        var text =
            labels.isEmpty
            ? "Nothing was selected."
            : "Saved \(labels.formatted(.list(type: .and)))."
        if result.missingImages > 0 { text += " " + missingImagesText(result.missingImages) }
        return text
    }

    static let nothingImportedText = "Nothing to import from this file."

    private static let restartAfterImportText = "Quit and reopen Nanocast to finish."

    static func raycastText(_ outcome: RaycastOutcome) -> String {
        var parts: [String] = []
        if let applied = appliedText(outcome.summary) { parts.append(applied) }
        if outcome.clipboardImported > 0 {
            parts.append("Imported \(counted(outcome.clipboardImported, "clipboard entry", "clipboard entries")).")
        }
        var message = parts.isEmpty ? nothingImportedText : parts.joined(separator: " ")
        if outcome.missingImages > 0 { message += " " + missingImagesText(outcome.missingImages) }
        if !parts.isEmpty { message += " \(restartAfterImportText)" }
        return message
    }

    static func appliedText(_ s: SettingsBackup.ApplySummary) -> String? {
        var parts: [String] = []
        if s.settingsFields > 0 { parts.append(counted(s.settingsFields, "setting", "settings")) }
        if s.hotkeys > 0 { parts.append(counted(s.hotkeys, "shortcut", "shortcuts")) }
        if s.favorites > 0 { parts.append(counted(s.favorites, "favorite", "favorites")) }
        if s.hiddenItems > 0 { parts.append(counted(s.hiddenItems, "hidden item", "hidden items")) }
        if s.aliases > 0 { parts.append(counted(s.aliases, "alias", "aliases")) }
        if s.pinnedEmoji > 0 {
            parts.append(counted(s.pinnedEmoji, "pinned emoji or symbol", "pinned emoji and symbols"))
        }
        if s.customCommands > 0 {
            parts.append(counted(s.customCommands, "custom command", "custom commands"))
        }
        if s.windowLayouts > 0 { parts.append(counted(s.windowLayouts, "window layout", "window layouts")) }
        if s.windowRooms > 0 { parts.append(counted(s.windowRooms, "room", "rooms")) }
        if s.customWindowSizes > 0 {
            parts.append(counted(s.customWindowSizes, "custom window size", "custom window sizes"))
        }
        guard !parts.isEmpty else { return nil }
        return "Applied \(parts.formatted(.list(type: .and)))."
    }

    private static func counted(_ count: Int, _ one: String, _ other: String) -> String {
        count == 1 ? "1 \(one)" : "\(count) \(other)"
    }

    private static func missingImagesText(_ count: Int) -> String {
        count == 1
            ? "1 image was unavailable and skipped." : "\(count) images were unavailable and skipped."
    }

    static var settingsFilePath: String {
        (AppPaths.settingsFile().path as NSString).abbreviatingWithTildeInPath
    }

    /// Turning the mirror on over a file that already exists asks which side wins; nil is Cancel.
    static func settingsFileChange(enabling enabled: Bool, core: AppCore) async -> SettingsFileChange? {
        guard enabled else { return .stop }
        guard FileManager.default.fileExists(atPath: AppPaths.settingsFile().path) else {
            return .start(importing: false)
        }
        let choice = await core.choose(
            title: "Import the existing settings file?",
            message: """
                \(settingsFilePath) already exists. Import applies its settings here; Replace \
                overwrites it with the current ones.
                """,
            symbol: importSymbol,
            options: [
                DialogAction(title: "Import"),
                DialogAction(title: "Replace", role: .destructive),
                DialogAction(title: "Cancel", role: .cancel)
            ],
            defaultIndex: 0)
        switch choice {
        case 0: return .start(importing: true)
        case 1: return .start(importing: false)
        default: return nil
        }
    }

    static func revealSettingsFile() {
        AppLauncher.showInFinder(AppPaths.settingsFile())
    }

    static func confirmExecutableImport(
        core: AppCore, commands: Int, shortcuts: Int
    ) async
        -> Bool
    {
        guard commands > 0 || shortcuts > 0 else { return true }
        return await core.confirm(
            title: "Import executable commands?",
            message: """
                This backup contains \(counted(commands, "custom command", "custom commands")) and \
                \(counted(shortcuts, "global shortcut", "global shortcuts")). \
                Custom commands can run arbitrary shell code. Only import files you trust.
                """,
            symbol: importSymbol, confirmTitle: "Import", confirmRole: .standard)
    }

    private static func dateStamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }

    private static let importSymbol = "square.and.arrow.down"
    private static let exportSymbol = "square.and.arrow.up"

    private static func present(
        core: AppCore, title: String, message: String, symbol: String, tone: DialogTone = .danger
    ) async {
        await core.showNotice(title: title, message: message, symbol: symbol, tone: tone)
    }
}

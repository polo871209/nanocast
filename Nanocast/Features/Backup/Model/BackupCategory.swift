import Foundation

enum BackupCategory: String, CaseIterable, Codable, Identifiable, Sendable {
    case configuration
    case clipboard
    case notes
    case customCommands
    case windowManagement
    case learning

    var id: Self { self }

    struct Descriptor: Sendable {
        let label: String
        let symbol: String
        let tint: IconTint
        let subpath: String
    }

    var descriptor: Descriptor {
        switch self {
        case .configuration:
            return .init(
                label: "Settings & Shortcuts", symbol: "slider.horizontal.3", tint: .gray,
                subpath: "settings.json")
        case .clipboard:
            return .init(
                label: "Clipboard History", symbol: "list.clipboard.fill", tint: .indigo,
                subpath: "clipboard")
        case .notes:
            return .init(label: "Notes", symbol: "text.page.fill", tint: .yellow, subpath: "notes")
        case .customCommands:
            return .init(
                label: "Custom Commands", symbol: "terminal.fill", tint: .graphite,
                subpath: "custom-commands.json")
        case .windowManagement:
            return .init(
                label: "Window Management", symbol: "macwindow", tint: .mint,
                subpath: "window-management.json")
        case .learning:
            return .init(
                label: "Launcher Learning", symbol: "chart.line.uptrend.xyaxis", tint: .gray,
                subpath: "learning")
        }
    }

    /// Nil where a number would say nothing.
    func countText(_ count: Int) -> String? {
        switch self {
        case .configuration: return nil
        case .clipboard: return count == 1 ? "1 clip" : "\(count) clips"
        case .notes: return count == 1 ? "1 note" : "\(count) notes"
        case .customCommands: return count == 1 ? "1 custom command" : "\(count) custom commands"
        case .windowManagement:
            return count == 1 ? "1 layout, room or size" : "\(count) layouts, rooms and sizes"
        case .learning: return count == 1 ? "1 record" : "\(count) records"
        }
    }

    static let all = Set(BackupCategory.allCases)

    static func ordered(_ selection: Set<BackupCategory>) -> [BackupCategory] {
        allCases.filter(selection.contains)
    }
}

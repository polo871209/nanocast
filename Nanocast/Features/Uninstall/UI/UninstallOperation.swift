import Foundation

@MainActor
struct UninstallOperation {
    let confirm: @MainActor (String, String) async -> Bool
    let quit: @MainActor (String, URL) async -> Bool
    let moveToTrash: @MainActor ([UninstallCandidate]) async -> UninstallReport
    let showNotice: @MainActor (String, String) async -> Void
    let showMessage: @MainActor (String) -> Void

    func perform(
        app: AppEntry, items: [UninstallCandidate], isRunning: Bool, session: UninstallSession,
        onReport: @MainActor (UninstallReport) async -> Void
    ) async {
        let size = MeasuredSize(bytes: items.reduce(0) { $0 + ($1.size?.bytes ?? 0) }).formatted
        var message =
            items.count == 1
            ? "1 item (\(size)) will be moved to the Trash, where you can put it back."
            : "\(items.count) items (\(size)) will be moved to the Trash, where you can put them back."
        if isRunning { message += " " + "\(app.name) will quit first." }
        guard await confirm("Uninstall “\(app.name)”?", message) else { return }

        session.setTrashing(true)
        // An app still quitting rewrites its saved state and preferences behind the trash.
        if let bundleID = app.bundleID, await !quit(bundleID, app.url) {
            session.setTrashing(false)
            await showNotice("Nothing Was Moved", "\(app.name) didn’t quit. Quit it, then try again.")
            return
        }
        let report = await moveToTrash(items)
        session.setTrashing(false)
        await onReport(report)
        await presentReport(report)
    }

    private func presentReport(_ report: UninstallReport) async {
        guard report.hasFailures else {
            guard report.trashedCount > 0 else { return }
            let freed = MeasuredSize(bytes: report.freedBytes).formatted
            let moved = report.trashedCount == 1 ? "1 item" : "\(report.trashedCount) items"
            showMessage("Moved \(moved) to the Trash · \(freed)")
            return
        }
        let listed = report.failed.prefix(5).map { "\($0.name) — \($0.reason)" }
        let remaining = report.failed.count - listed.count
        await showNotice(
            report.trashedCount > 0
                ? "Some Items Weren’t Moved" : "Nothing Was Moved",
            listed.joined(separator: "\n")
                + (remaining > 0 ? "\n" + "and \(remaining) more." : "")
        )
    }
}

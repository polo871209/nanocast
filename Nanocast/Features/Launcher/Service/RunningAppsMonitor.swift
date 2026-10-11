import AppKit

@MainActor
@Observable
final class RunningAppsMonitor {
    private(set) var runningBundleIDs: Set<String> = []
    private var runningAppPaths: Set<String> = []
    @ObservationIgnored private var pathsByPID: [pid_t: String] = [:]
    @ObservationIgnored private var observation: NSKeyValueObservation?

    init() {
        observation = NSWorkspace.shared.observe(
            \.runningApplications, options: .initial
        ) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
    }

    func isRunning(_ app: AppEntry) -> Bool {
        app.kind == .application && app.bundleID != nil && runningAppPaths.contains(app.id)
    }

    /// Helpers and agents fire these too, so republish only on a real change.
    private func refresh() {
        let apps = NSWorkspace.shared.runningApplications
        let live = Set(apps.map(\.processIdentifier))
        pathsByPID = pathsByPID.filter { live.contains($0.key) }
        for app in apps where pathsByPID[app.processIdentifier] == nil {
            // bundleURL is a LaunchServices round trip, so resolve only apps not seen before.
            if let url = app.bundleURL {
                pathsByPID[app.processIdentifier] = url.resolvingSymlinksInPath().standardizedFileURL.path
            }
        }
        let bundleIDs = Set(apps.compactMap(\.bundleIdentifier))
        let paths = Set(pathsByPID.values)
        if bundleIDs != runningBundleIDs { runningBundleIDs = bundleIDs }
        if paths != runningAppPaths { runningAppPaths = paths }
    }
}

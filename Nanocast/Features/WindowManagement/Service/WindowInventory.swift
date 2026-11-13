import AppKit
@preconcurrency import ApplicationServices

@MainActor
enum WindowInventory {
    private static let sweepTimeout: Float = 0.2

    struct Element {
        let bundleID: String
        let app: NSRunningApplication
        let application: AXUIElement
        let window: AXUIElement
    }

    struct Snapshot {
        var screens: [WindowLayoutScreen]
        var windows: [WindowLayoutWindow]
        var elements: [Int: Element]
        var unavailableApps: Set<String> = []
    }

    static func snapshot(positionableOnly: Bool = false) -> Snapshot {
        let geometry = AXGeometry(screens: NSScreen.screens)
        var windows: [WindowLayoutWindow] = []
        var elements: [Int: Element] = [:]
        var unavailableApps = Set<String>()

        for app in candidates() {
            guard let bundleID = app.bundleIdentifier else { continue }
            let application = AXWindowAccess.application(
                for: app.processIdentifier, timeout: sweepTimeout)
            guard Permissions.canControl(app), let reported = try? AXWindowAccess.windows(in: application)
            else {
                unavailableApps.insert(bundleID)
                continue
            }
            for window in reported {
                AXUIElementSetMessagingTimeout(window, sweepTimeout)
                guard let frame = eligibleFrame(window, positionableOnly: positionableOnly)
                else { continue }
                let handle = windows.count
                windows.append(
                    WindowLayoutWindow(
                        handle: handle, bundleID: bundleID, frame: frame,
                        title: AXWindowAccess.string(window, kAXTitleAttribute) ?? ""))
                elements[handle] = Element(
                    bundleID: bundleID, app: app, application: application, window: window)
            }
        }
        return Snapshot(
            screens: AXScreens.layoutScreens(geometry: geometry), windows: windows,
            elements: elements, unavailableApps: unavailableApps)
    }

    static func unclaimedWindows(
        of application: AXUIElement, excluding claimed: some Collection<AXUIElement>
    ) -> [AXUIElement] {
        guard let windows = try? AXWindowAccess.windows(in: application) else { return [] }
        return windows.filter { window in
            AXUIElementSetMessagingTimeout(window, sweepTimeout)
            guard eligibleFrame(window, positionableOnly: true) != nil else { return false }
            return !claimed.contains { CFEqual($0, window) }
        }
    }

    static func candidates() -> [NSRunningApplication] {
        let own = Bundle.main.bundleIdentifier
        let listed = NSWorkspace.shared.runningApplications.filter { $0.processIdentifier > 0 }
        let unlisted = windowOwnerPIDs().subtracting(listed.map(\.processIdentifier))
            .compactMap(NSRunningApplication.init(processIdentifier:))
        return (listed + unlisted).filter {
            $0.activationPolicy == .regular && !$0.isTerminated && $0.bundleIdentifier != own
        }
    }

    /// Xcode's Device Hub respawns at launch, so the workspace lists it with pid -1.
    static func owningProcess(of app: NSRunningApplication) -> NSRunningApplication {
        guard app.processIdentifier <= 0, let bundleID = app.bundleIdentifier else { return app }
        return windowOwnerPIDs().lazy.compactMap(NSRunningApplication.init(processIdentifier:))
            .first { $0.bundleIdentifier == bundleID } ?? app
    }

    private static func windowOwnerPIDs() -> Set<pid_t> {
        let options: CGWindowListOption = [.optionAll, .excludeDesktopElements]
        guard let listing = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]]
        else { return [] }
        return Set(
            listing.lazy.filter { $0[kCGWindowLayer as String] as? Int == 0 }
                .compactMap { $0[kCGWindowOwnerPID as String] as? pid_t })
    }

    static func application(for bundleID: String) -> (AXUIElement, NSRunningApplication)? {
        guard
            let listed = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
                .first(where: { Permissions.canControl($0) })
        else { return nil }
        let app = owningProcess(of: listed)
        return (AXWindowAccess.application(for: app.processIdentifier), app)
    }

    private static func eligibleFrame(
        _ window: AXUIElement, positionableOnly: Bool
    ) -> CGRect? {
        guard
            AXWindowAccess.string(window, kAXSubroleAttribute)
                == (kAXStandardWindowSubrole as String)
        else { return nil }
        guard AXWindowAccess.bool(window, kAXMinimizedAttribute) != true,
            !AXWindowAccess.isFullScreen(window), let frame = AXWindowAccess.frame(of: window),
            frame.width > 0, frame.height > 0
        else { return nil }
        guard !positionableOnly || AXWindowAccess.isSettable(kAXPositionAttribute, on: window)
        else { return nil }
        return frame
    }
}

import AppKit

@MainActor
final class ClipboardManager {
    static let internalType = NSPasteboard.PasteboardType("com.nanocast.internal")

    static let sensitiveTypes: Set<NSPasteboard.PasteboardType> = [
        .init("org.nspasteboard.ConcealedType"),
        .init("org.nspasteboard.TransientType"),
        .init("com.apple.is-sensitive")
    ]

    private let store: ClipboardStore
    private let settings: AppSettings
    private var timer: Timer?
    private var sessionTokens: [NotificationToken] = []
    private var lastChangeCount = 0
    private var isCapturing = false

    init(store: ClipboardStore, settings: AppSettings) {
        self.store = store
        self.settings = settings
    }

    isolated deinit {
        timer?.invalidate()
    }

    func start() {
        guard !isCapturing else { return }
        isCapturing = true
        installSessionObservers()
        startPolling()
    }

    func stop() {
        isCapturing = false
        sessionTokens = []
        stopPolling()
    }

    private func installSessionObservers() {
        guard sessionTokens.isEmpty else { return }
        let workspace = NSWorkspace.shared.notificationCenter
        let distributed = DistributedNotificationCenter.default()
        let transitions: [(NotificationCenter, Notification.Name, Bool)] = [
            (workspace, NSWorkspace.sessionDidResignActiveNotification, false),
            (workspace, NSWorkspace.sessionDidBecomeActiveNotification, true),
            (workspace, NSWorkspace.screensDidSleepNotification, false),
            (workspace, NSWorkspace.screensDidWakeNotification, true),
            (distributed, .init("com.apple.screensaver.didstart"), false),
            (distributed, .init("com.apple.screensaver.didstop"), true)
        ]
        sessionTokens = transitions.map { center, name, polls in
            NotificationToken(
                center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { polls ? self?.startPolling() : self?.stopPolling() }
                }, center: center)
        }
    }

    private func startPolling() {
        guard isCapturing, timer == nil else { return }
        lastChangeCount = NSPasteboard.general.changeCount
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.poll() }
        }
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func stopPolling() {
        timer?.invalidate()
        timer = nil
    }

    func prepareForNanocastPasteboardMutation() {
        guard isCapturing else { return }
        poll()
    }

    nonisolated static let maxCapturedFiles = 32

    nonisolated static let volatileRoots = [
        "/tmp/", "/var/tmp/", "/var/folders/", NSHomeDirectory() + "/Library/Caches/"
    ]

    /// Another app's container is closed to us, so a copy it stages there beside pixels is scratch.
    nonisolated static func volatileRoots(
        on pasteboard: NSPasteboard, copiedFrom bundleID: String?,
        containers: String = NSHomeDirectory() + "/Library/Containers/",
        roots: [String] = volatileRoots
    ) -> [String] {
        guard let bundleID, pasteboard.availableType(from: [.png, .tiff]) != nil else { return roots }
        return roots + [containers + bundleID + "/"]
    }

    nonisolated static func fileURLs(
        on pasteboard: NSPasteboard, volatileRoots roots: [String] = volatileRoots
    ) -> [String]? {
        let durable = PasteboardFiles.urls(on: pasteboard, limit: maxCapturedFiles) {
            isDurable($0, roots: roots)
        }
        guard !durable.isEmpty else { return nil }
        return durable.map(\.standardizedFileURL.path).reversed()
    }

    nonisolated private static func isDurable(_ url: URL, roots: [String]) -> Bool {
        guard FileManager.default.fileExists(atPath: url.path) else { return false }
        var path = url.resolvingSymlinksInPath().path
        if path.hasPrefix("/private/") { path.removeFirst("/private".count) }
        return !roots.contains { path.hasPrefix($0) }
    }

    private func poll() {
        let pb = NSPasteboard.general
        guard pb.changeCount != lastChangeCount else { return }
        lastChangeCount = pb.changeCount

        if pb.types?.contains(Self.internalType) == true { return }

        if let types = pb.types, !Set(types).isDisjoint(with: Self.sensitiveTypes) { return }

        let sourceBundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        if let sourceBundleID, settings.clipboardDisabledApps.contains(sourceBundleID) { return }

        let roots = Self.volatileRoots(on: pb, copiedFrom: sourceBundleID)
        if let paths = Self.fileURLs(on: pb, volatileRoots: roots) {
            store.addFiles(paths, sourceBundleID: sourceBundleID)
            return
        }

        if let text = pb.string(forType: .string) {
            guard text.utf8.count <= Self.maxTextBytes else { return }
            if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                guard text.count <= ClipboardStore.maxTextLength else { return }
                store.addText(text, sourceBundleID: sourceBundleID)
                return
            }
        }

        // NSPasteboard autoreleases a full copy; drain it before the transcode decodes the image.
        if let type = pb.availableType(from: [.png, .tiff]),
            let data = autoreleasepool(invoking: { pb.data(forType: type) })
        {
            store.addImage(data, isPNG: type == .png, sourceBundleID: sourceBundleID)
            return
        }

        guard let text = Self.plainText(fromRichTextOn: pb),
            !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            text.count <= ClipboardStore.maxTextLength
        else { return }
        store.addText(text, sourceBundleID: sourceBundleID)
    }

    private static let maxImportedRichTextBytes = 256 * 1024
    private static let maxTextBytes = ClipboardStore.maxTextLength * 16

    static func plainText(fromRichTextOn pasteboard: NSPasteboard) -> String? {
        if let rtf = pasteboard.data(forType: .rtf) {
            guard rtf.count <= maxImportedRichTextBytes else { return nil }
            return NSAttributedString(rtf: rtf, documentAttributes: nil)?.string
        }
        guard let html = pasteboard.data(forType: .html), html.count <= maxImportedRichTextBytes
        else { return nil }
        return NSAttributedString(html: html, documentAttributes: nil)?.string
    }
}

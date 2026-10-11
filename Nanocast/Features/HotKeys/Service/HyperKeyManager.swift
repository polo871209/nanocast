import AppKit
import Carbon.HIToolbox

@MainActor
@Observable
final class HyperKeyManager: HealthCheckable {
    enum Status: Codable, Equatable, Sendable {
        case off
        case active
        case needsAccessibility
        case blocked(appName: String)
        case remapUnavailable
        case paused
    }

    private(set) var status: Status = .off

    @ObservationIgnored var onProblem: ((String) -> Void)?
    @ObservationIgnored weak var healthTicker: HealthTicker?

    @ObservationIgnored private let settings: AppSettings
    @ObservationIgnored private let hotKeys: HotKeyManager
    @ObservationIgnored private let tap = HyperKeyTap()
    @ObservationIgnored private lazy var remapper = KeyboardRemapper<HIDEventSystem>(
        instanceLock: instanceLock)
    @ObservationIgnored private let secureInput = SecureInputMonitor()
    @ObservationIgnored private let instanceLock = RemapInstanceLock(
        url: .temporaryDirectory.appending(path: "com.nanocast.hyper-key.lock"))
    @ObservationIgnored private var observers: [NotificationToken] = []
    @ObservationIgnored private var darwinObservers: [DarwinNotificationToken] = []
    @ObservationIgnored private var runningAppsObservation: NSKeyValueObservation?
    @ObservationIgnored private var settingsObservation: ObservationTracking.Token?
    @ObservationIgnored private var permissionRetry: Task<Void, Never>?
    @ObservationIgnored private var isTerminating = false
    @ObservationIgnored private var pauseReasons: Set<PauseReason> = []

    private enum PauseReason {
        case asleep, screenLocked, sessionInactive
    }

    init(settings: AppSettings, hotKeys: HotKeyManager) {
        self.settings = settings
        self.hotKeys = hotKeys
    }

    func start() {
        secureInput.onChange = { [weak self] _ in self?.secureInputChanged() }
        tap.onUnmappedCapsLock = { [weak self] in self?.repairRemap() }
        remapper.onKeyboardConnected = { [weak self] in self?.updateForwarding() }
        remapper.clearLeftovers()
        observeSettings()
        observeSystem()
        secureInput.start()
        apply()
    }

    func restart() {
        stop(.off)
        apply()
    }

    /// The HID remap outlives the process, so hand the key back before exiting.
    func prepareForTermination() {
        isTerminating = true
        permissionRetry?.cancel()
        permissionRetry = nil
        observers.removeAll()
        darwinObservers.removeAll()
        runningAppsObservation = nil
        stop(.off)
    }

    func diagnostics() -> HyperKeyDiagnostics {
        let key = settings.hyperKey
        let keyboards = remapper.keyboards
        return HyperKeyDiagnostics(
            isActive: status == .active,
            activeKeyTitle: status == .active ? key.title : nil,
            eventTapEnabled: tap.isEnabled,
            runLoopSourceValid: tap.runLoopSourceIsValid,
            remappedKeyboards: remapper.remappedKeyboardNames,
            conflictingApps: HyperKeyConflictScanner.runningConflicts(),
            karabinerVirtualKeyboards: keyboards.map(\.name).filter(
                HyperKeyConflictPolicy.isKarabinerVirtualKeyboard),
            karabinerConflict: remapper.sawKarabinerConflict
                || HyperKeyConflictScanner.karabinerRemaps(key),
            capsLockMappingConflicts: key == .capsLock
                ? HyperKeyConflictScanner.capsLockRemaps().map { name(of: $0, among: keyboards) }
                : [],
            takeover: takeover(),
            keyboardTaps: HyperKeyConflictScanner.keyboardTaps(),
            secureInputCompatibilityActive: status == .active && isSecureInputCompatible,
            secureInput: secureInput.report())
    }

    /// Read on demand: another app taking the key over leaves nothing for Nanocast to observe.
    func takeover() -> HyperKeyDiagnostics.Takeover? {
        guard status == .active else { return nil }
        let keyboards = remapper.overriddenKeyboardNames
        guard !keyboards.isEmpty else { return nil }
        let suspects =
            HyperKeyConflictScanner.runningConflicts().map(\.name)
            + HyperKeyConflictScanner.keyboardTaps().map(\.appName)
        return HyperKeyDiagnostics.Takeover(
            keyboards: keyboards,
            likelyApps: suspects.reduce(into: []) { apps, app in
                if !apps.contains(app) { apps.append(app) }
            })
    }

    private func apply() {
        guard !isTerminating else { return }
        let key = settings.hyperKey
        guard let route = key.route(secureInputCompatible: isSecureInputCompatible) else {
            return stop(.off)
        }
        if runningAppsObservation == nil { observeBlockingApps() }
        if let blocker = HyperKeyConflictScanner.runningBlocker() {
            return block(by: blocker, polling: false)
        }
        guard pauseReasons.isEmpty else { return stop(.paused) }
        guard Permissions.isAccessibilityTrusted() else {
            return retryLater(.needsAccessibility, polling: false)
        }
        guard instanceLock.acquire() else { return block(by: otherInstanceName, polling: true) }
        setRoute(route)
        guard tap.install() else { return retryLater(.needsAccessibility, polling: false) }
        if key == .capsLock, remapper.mapping == nil { tap.unlatchCapsLock() }
        // A modifier needs no remap, so cleanup still pending on some keyboard cannot block it.
        let update = remapper.apply(route.remap)
        guard update != .failed || route.remap == nil else {
            return retryLater(.remapUnavailable, polling: true)
        }
        if update == .unconfirmed {
            healthTicker?.subscribe(self, polling: true)
        } else {
            healthTicker?.unsubscribe(self)
        }
        status = .active
        updateForwarding()
        syncSecureInputHotKeys()
    }

    private func block(by appName: String, polling: Bool) {
        if status != .blocked(appName: appName) {
            onProblem?("Quit \(appName) to use the Hyper Key")
        }
        retryLater(.blocked(appName: appName), polling: polling)
    }

    /// Nothing announces a lost remap or a quitting second instance, so only those poll.
    private func retryLater(_ status: Status, polling: Bool) {
        stop(status, retryPolling: polling)
    }

    private func stop(_ status: Status, retryPolling: Bool? = nil) {
        setRoute(nil)
        tap.tearDown()
        remapper.apply(nil)
        instanceLock.release()
        if let retryPolling {
            healthTicker?.subscribe(self, polling: retryPolling)
        } else {
            healthTicker?.unsubscribe(self)
        }
        if status == .off { runningAppsObservation = nil }
        if self.status != status { self.status = status }
        syncSecureInputHotKeys()
    }

    private func setRoute(_ route: HyperKeyRoute?) {
        tap.configure(
            route: route, includesShift: settings.hyperKeyIncludesShift,
            quickPress: settings.hyperKeyQuickPress)
        hotKeys.capture.hyperRoute = route
    }

    private var otherInstanceName: String {
        instanceLock.holder().flatMap { NSRunningApplication(processIdentifier: $0)?.localizedName }
            ?? "Nanocast"
    }

    private func repairRemap() {
        guard status == .active else { return }
        let result = remapper.repair()
        guard result != .failed else { return retryLater(.remapUnavailable, polling: true) }
        if result == .changed, settings.hyperKey == .capsLock { tap.unlatchCapsLock() }
    }

    private var isSecureInputCompatible: Bool {
        settings.hyperKey.supportsSecureInputCompatibility && settings.hyperKeySecureInputCompatibility
    }

    /// A delayed write gets one recheck with the tap and recovery journal still in place.
    func healthCheck() {
        guard status == .active else { return apply() }
        healthTicker?.unsubscribe(self)
        remapper.retryUnconfirmed()
    }

    /// macOS drops a tap whose grant is revoked, so rebuilding also re-checks the grant.
    private func recoverTap() {
        guard status == .active, tap.isEnabled != true else { return }
        tap.tearDown()
        apply()
    }

    /// tccd announces a change before the new grant reads back, so the retry waits a beat.
    private func permissionsChanged() {
        guard !isTerminating else { return }
        permissionRetry?.cancel()
        permissionRetry = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            self?.apply()
        }
    }

    private func secureInputChanged() {
        // The tap saw neither end of anything typed inside, so a half-held chord is stale.
        tap.cancelHold()
        updateForwarding()
        syncSecureInputHotKeys()
    }

    /// Inside Secure Input only Carbon hotkeys fire: ⌃ equivalents when compatible, else a hint.
    private func syncSecureInputHotKeys() {
        let isInside = status == .active && secureInput.isActive
        hotKeys.setSecureInputEquivalents(
            includesShift: isInside && isSecureInputCompatible ? settings.hyperKeyIncludesShift : nil)
        let swallowsCapsLock = isInside && settings.hyperKey == .capsLock && !isSecureInputCompatible
        hotKeys.setSecureInputHint(
            swallowsCapsLock ? KeyShortcut(carbonKeyCode: kVK_F18, carbonModifiers: 0) : nil
        ) { [weak self] in
            self?.onProblem?("The Hyper Key can't work while Secure Input is on")
        }
    }

    private func updateForwarding() {
        if status == .active { tap.updateForwarding() }
    }

    private func observeSettings() {
        settingsObservation = observeChanges(
            of: { [settings] in HyperKeyPreferences(settings) },
            onChange: { [weak self] in self?.apply() })
    }

    private func observeSystem() {
        let workspace = NSWorkspace.shared.notificationCenter
        let distributed = DistributedNotificationCenter.default()
        observers = [
            observe(workspace, NSWorkspace.didActivateApplicationNotification) { $0.updateForwarding() },
            observe(workspace, NSWorkspace.willSleepNotification) { $0.pause(.asleep) },
            observe(workspace, NSWorkspace.didWakeNotification) { $0.resume(.asleep) },
            observe(workspace, NSWorkspace.sessionDidResignActiveNotification) {
                $0.pause(.sessionInactive)
            },
            observe(workspace, NSWorkspace.sessionDidBecomeActiveNotification) {
                $0.resume(.sessionInactive)
            },
            // Caps Lock has to be Caps Lock again for a password typed at the lock screen.
            observe(distributed, Notification.Name("com.apple.screenIsLocked")) {
                $0.pause(.screenLocked)
            },
            observe(distributed, Notification.Name("com.apple.screenIsUnlocked")) {
                $0.resume(.screenLocked)
            }
        ]
        darwinObservers = [
            DarwinNotificationToken("com.apple.coregraphics.eventTapRemoved") { [weak self] in
                self?.recoverTap()
            },
            DarwinNotificationToken("com.apple.tcc.access.changed") { [weak self] in
                self?.permissionsChanged()
            }
        ]
    }

    private func pause(_ reason: PauseReason) {
        pauseReasons.insert(reason)
        apply()
    }

    private func resume(_ reason: PauseReason) {
        pauseReasons.remove(reason)
        apply()
    }

    private func observe(
        _ center: NotificationCenter, _ name: Notification.Name,
        _ handler: @escaping @Sendable @MainActor (HyperKeyManager) -> Void
    ) -> NotificationToken {
        NotificationToken(
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    handler(self)
                }
            }, center: center)
    }

    /// KVO, because launch notifications skip menu-bar apps such as the known blockers.
    private func observeBlockingApps() {
        runningAppsObservation = NSWorkspace.shared.observe(
            \.runningApplications, options: [.old, .new]
        ) { [weak self] _, change in
            let bundleIDs = ((change.newValue ?? []) + (change.oldValue ?? [])).compactMap(\.bundleIdentifier)
            MainActor.assumeIsolated {
                let isBlocker = { HyperKeyConflictPolicy.severity(ofBundleID: $0) == .blocking }
                guard bundleIDs.contains(where: isBlocker) else { return }
                self?.apply()
            }
        }
    }

    private func name(
        of identity: HyperKeyConflictPolicy.KeyboardIdentity, among keyboards: [HIDEventSystem.Keyboard]
    ) -> String {
        if identity.isDefault { return "All keyboards" }
        return keyboards.first {
            $0.vendorID == identity.vendorID && $0.productID == identity.productID
        }?.name ?? "Keyboard \(String(identity.vendorID))-\(String(identity.productID))"
    }
}

private struct HyperKeyPreferences: Equatable, Sendable {
    let key: HyperKeyPhysicalKey
    let isSecureInputCompatible: Bool
    let includesShift: Bool
    let quickPress: HyperKeyQuickPress

    @MainActor
    init(_ settings: AppSettings) {
        key = settings.hyperKey
        isSecureInputCompatible = settings.hyperKeySecureInputCompatibility
        includesShift = settings.hyperKeyIncludesShift
        quickPress = settings.hyperKeyQuickPress
    }
}

import CoreGraphics
import OSLog

@MainActor
final class ClipboardTextIndexer {
    private let store: ClipboardStore
    private let canRun: () -> Bool
    private let extract: @Sendable (ClipboardItem) async throws -> String
    private let retryDelay: TimeInterval
    private let delay: Duration
    private var task: Task<Void, Never>?
    private var isEnabled = false
    private var waitingForRetry = false
    private static let idleWindow: TimeInterval = 2
    private static let maxIdleWait: TimeInterval = 60
    private static let logger = Logger(subsystem: "com.nanocast", category: "ClipboardText")

    init(
        store: ClipboardStore, delay: Duration = .milliseconds(250), retryDelay: TimeInterval = 30,
        canRun: @escaping () -> Bool,
        extract: @escaping @Sendable (ClipboardItem) async throws -> String = ClipboardTextWorker.extract
    ) {
        self.store = store
        self.delay = delay
        self.retryDelay = retryDelay
        self.canRun = canRun
        self.extract = extract
    }

    isolated deinit {
        task?.cancel()
    }

    static var isSystemIdle: Bool {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .null) >= idleWindow
    }

    func start() {
        isEnabled = true
        schedule()
    }

    func stop() {
        isEnabled = false
        task?.cancel()
    }

    func waitUntilStopped() async {
        await task?.value
    }

    func schedule() {
        guard isEnabled else { return }
        if waitingForRetry {
            task?.cancel()
            return
        }
        guard task == nil else { return }
        let delay = delay
        task = Task(priority: .background) { [weak self] in
            defer {
                self?.task = nil
                self?.waitingForRetry = false
                if Task.isCancelled, self?.isEnabled == true { self?.schedule() }
            }
            var idleWait = Self.idleWindow
            while !Task.isCancelled {
                do { try await Task.sleep(for: delay) } catch { return }
                guard let self, self.isEnabled else { return }
                guard let item = self.store.nextExtractionItem() else {
                    guard let retry = self.store.nextExtractionRetry else { return }
                    self.waitingForRetry = true
                    do { try await Task.sleep(for: .seconds(max(0, retry.timeIntervalSinceNow))) } catch {
                        return
                    }
                    self.waitingForRetry = false
                    continue
                }
                guard self.canRun() else {
                    do { try await Task.sleep(for: .seconds(idleWait)) } catch { return }
                    idleWait = min(idleWait * 2, Self.maxIdleWait)
                    continue
                }
                idleWait = Self.idleWindow
                let generation = self.store.extractionGeneration
                let extract = self.extract
                let worker = Task.detached(priority: .background) { try await extract(item) }
                do {
                    let text = try await withTaskCancellationHandler {
                        try await worker.value
                    } onCancel: {
                        worker.cancel()
                    }
                    try Task.checkCancellation()
                    self.store.setExtractedText(text, for: item, generation: generation)
                } catch is CancellationError {
                    return
                } catch {
                    guard !Task.isCancelled else { return }
                    Self.logger.error(
                        "Clipboard text extraction failed: \(String(describing: error), privacy: .private)")
                    self.store.recordExtractionFailure(
                        for: item, generation: generation,
                        retryAt: Date().addingTimeInterval(self.retryDelay))
                }
            }
        }
    }
}

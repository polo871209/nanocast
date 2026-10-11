import Foundation

@MainActor
protocol HealthCheckable: AnyObject {
    func healthCheck()
}

/// Runs health checks on permission and event-tap changes; `polling` adds a one-second timer.
@MainActor
final class HealthTicker {
    private struct Subscriber {
        weak var value: (any HealthCheckable)?
        var polling: Bool
    }

    private var subscribers: [ObjectIdentifier: Subscriber] = [:]
    private var timer: Timer?
    private var darwinTokens: [DarwinNotificationToken] = []
    private var distributedToken: NotificationToken?
    private var pendingCheck: Task<Void, Never>?

    func subscribe(_ subscriber: any HealthCheckable, polling: Bool = false) {
        subscribers[ObjectIdentifier(subscriber)] = Subscriber(value: subscriber, polling: polling)
        observeEvents()
        syncTimer()
    }

    func unsubscribe(_ subscriber: any HealthCheckable) {
        subscribers.removeValue(forKey: ObjectIdentifier(subscriber))
        syncTimer()
        if subscribers.isEmpty { stopObserving() }
    }

    /// tccd announces a change before the new grant reads back, so the check waits a beat.
    private func eventArrived() {
        pendingCheck?.cancel()
        pendingCheck = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            self?.tick(pollingOnly: false)
        }
    }

    private func observeEvents() {
        guard darwinTokens.isEmpty else { return }
        darwinTokens = ["com.apple.tcc.access.changed", "com.apple.coregraphics.eventTapRemoved"].map {
            DarwinNotificationToken($0) { [weak self] in self?.eventArrived() }
        }
        let center = DistributedNotificationCenter.default()
        distributedToken = NotificationToken(
            center.addObserver(
                forName: Notification.Name("com.apple.accessibility.api"), object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.eventArrived() }
            }, center: center)
    }

    private func stopObserving() {
        pendingCheck?.cancel()
        pendingCheck = nil
        darwinTokens = []
        distributedToken = nil
    }

    private func syncTimer() {
        let needsTimer = subscribers.values.contains { $0.polling }
        guard needsTimer else {
            timer?.invalidate()
            timer = nil
            return
        }
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick(pollingOnly: true) }
        }
        timer.tolerance = 0.2
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func tick(pollingOnly: Bool) {
        for (key, subscriber) in subscribers {
            guard let value = subscriber.value else {
                subscribers.removeValue(forKey: key)
                continue
            }
            if subscriber.polling || !pollingOnly { value.healthCheck() }
        }
        syncTimer()
        if subscribers.isEmpty { stopObserving() }
    }
}

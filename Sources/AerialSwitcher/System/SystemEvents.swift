import AppKit
import Network

@MainActor
final class SystemEvents {
    private let monitor = NWPathMonitor()
    private var subscriptions: [(NotificationCenter, NSObjectProtocol)] = []
    private var clock: Task<Void, Never>?
    private var wasOnline = true

    init(tick: @escaping @MainActor () -> Void, clockChanged: @escaping @MainActor () -> Void,
         woke: @escaping @MainActor () -> Void, reconnected: @escaping @MainActor () -> Void) {
        clock = Task {
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(20)) } catch { return }
                tick()
            }
        }
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            observe(name, center: NSWorkspace.shared.notificationCenter, action: woke)
        }
        for name in [Notification.Name.NSSystemClockDidChange, .NSSystemTimeZoneDidChange] {
            observe(name, center: .default, action: clockChanged)
        }
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            MainActor.assumeIsolated {
                guard let self else { return }
                if online && !self.wasOnline { reconnected() }
                self.wasOnline = online
            }
        }
        monitor.start(queue: .main)
    }

    private func observe(_ name: Notification.Name, center: NotificationCenter, action: @escaping @MainActor () -> Void) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { action() }
        }
        subscriptions.append((center, token))
    }

    isolated deinit {
        clock?.cancel()
        monitor.cancel()
        for (center, token) in subscriptions { center.removeObserver(token) }
    }
}

import Combine
import Foundation
import Network

@MainActor
final class NetworkMonitor: ObservableObject {
    @Published private(set) var isConnected: Bool

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "FieldVisitTracker.NetworkMonitor")
    var onConnectionRestored: (() -> Void)?

    init(initiallyConnected: Bool = false, startsMonitoring: Bool = true) {
        isConnected = initiallyConnected
        monitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor [weak self] in
                self?.updateConnectionStatus(path.status == .satisfied)
            }
        }
        if startsMonitoring {
            monitor.start(queue: queue)
        }
    }

    deinit { monitor.cancel() }

    private func updateConnectionStatus(_ isConnected: Bool) {
        let wasConnected = self.isConnected
        self.isConnected = isConnected
        if isConnected && !wasConnected {
            onConnectionRestored?()
        }
    }

    #if DEBUG
    /// Test-only hook for verifying connectivity-driven synchronization.
    func setConnectionStatusForTesting(_ isConnected: Bool) {
        updateConnectionStatus(isConnected)
    }
    #endif
}

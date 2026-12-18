import Combine
import Foundation
import SwiftData
import SwiftUI

@main
struct FieldVisitTrackerApp: App {
    @StateObject private var environment: AppEnvironment
    @Environment(\.scenePhase) private var scenePhase

    init() {
        _environment = StateObject(wrappedValue: AppEnvironment())
    }

    var body: some Scene {
        WindowGroup {
            TodayVisitsView()
                .environmentObject(environment)
                .modelContainer(environment.modelContainer)
                .task { await environment.start() }
                .onChange(of: scenePhase) { _, phase in
                    guard phase == .active else { return }
                    Task { await environment.syncManager.syncEligibleVisits() }
                }
        }
    }
}

@MainActor
final class AppEnvironment: ObservableObject {
    let modelContainer: ModelContainer
    let networkMonitor: NetworkMonitor
    let syncManager: SyncManager
    private var hasStarted = false

    init() {
        let isUITesting = ProcessInfo.processInfo.arguments.contains("-uiTesting")
        do {
            modelContainer = try ModelContainer(
                for: Visit.self,
                configurations: ModelConfiguration(isStoredInMemoryOnly: isUITesting)
            )
        } catch {
            fatalError("Unable to create the local visit store: \(error.localizedDescription)")
        }
        let networkMonitor = NetworkMonitor()
        self.networkMonitor = networkMonitor
        syncManager = SyncManager(
            modelContext: ModelContext(modelContainer),
            api: Self.makeMockAPI(),
            networkMonitor: networkMonitor
        )
        networkMonitor.onConnectionRestored = { [weak self] in
            guard let self else { return }
            Task { await self.syncManager.syncEligibleVisits() }
        }
    }

    func start() async {
        guard !hasStarted else { return }
        hasStarted = true
        try? syncManager.recoverInterruptedUploads()
        await syncManager.syncEligibleVisits()
    }

    private static func makeMockAPI() -> MockVisitAPI {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-mockAPIBehavior"), arguments.indices.contains(index + 1) {
            switch arguments[index + 1] {
            case "failOnce": return MockVisitAPI(behavior: .failOnce)
            case "alwaysFail": return MockVisitAPI(behavior: .alwaysFail)
            default: break
            }
        }
        #endif
        return MockVisitAPI()
    }
}

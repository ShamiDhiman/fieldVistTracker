import SwiftData
import XCTest
@testable import FieldVisitTracker

@MainActor
final class FieldVisitTrackerTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext!
    private var networkMonitor: NetworkMonitor!

    override func setUpWithError() throws {
        container = try ModelContainer(
            for: Visit.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        context = ModelContext(container)
        networkMonitor = NetworkMonitor(initiallyConnected: true, startsMonitoring: false)
    }

    override func tearDownWithError() throws {
        context = nil
        container = nil
        networkMonitor = nil
    }

    func testLocalPersistenceStoresPendingVisit() throws {
        let viewModel = VisitsViewModel()

        XCTAssertTrue(viewModel.saveVisit(
            shopName: "North Market",
            outcome: .completed,
            note: "Met the manager.",
            in: context
        ))

        let visits = try context.fetch(FetchDescriptor<Visit>())
        XCTAssertEqual(visits.count, 1)
        XCTAssertEqual(visits.first?.shopName, "North Market")
        XCTAssertEqual(visits.first?.syncStatus, .pending)
    }

    func testVisitPersistsWhenStoreIsReopened() throws {
        let storeURL = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("FieldVisitTracker-\(UUID().uuidString).store")

        do {
            let container = try ModelContainer(
                for: Visit.self,
                configurations: ModelConfiguration(url: storeURL)
            )
            let firstLaunchContext = ModelContext(container)
            firstLaunchContext.insert(Visit(shopName: "Reopen Shop", outcome: .followUp))
            try firstLaunchContext.save()
        }

        let relaunchedContainer = try ModelContainer(
            for: Visit.self,
            configurations: ModelConfiguration(url: storeURL)
        )
        let relaunchedContext = ModelContext(relaunchedContainer)
        let visits = try relaunchedContext.fetch(FetchDescriptor<Visit>())

        XCTAssertEqual(visits.count, 1)
        XCTAssertEqual(visits.first?.shopName, "Reopen Shop")
        XCTAssertEqual(visits.first?.syncStatus, .pending)
    }

    func testDefaultMockDoesNotUploadWhileOfflineAndSyncsWhenConnectivityReturns() async throws {
        let offlineMonitor = NetworkMonitor(initiallyConnected: false, startsMonitoring: false)
        let visit = makeVisit()
        let api = MockVisitAPI()
        let manager = SyncManager(modelContext: context, api: api, networkMonitor: offlineMonitor)

        await manager.syncEligibleVisits()
        XCTAssertEqual(visit.syncStatus, .pending)
        let offlineAttempts = await api.attemptCount(for: visit.id)
        XCTAssertEqual(offlineAttempts, 0)

        let syncedAfterReconnect = expectation(description: "pending visit syncs after connectivity returns")
        offlineMonitor.onConnectionRestored = {
            Task {
                await manager.syncEligibleVisits()
                syncedAfterReconnect.fulfill()
            }
        }
        offlineMonitor.setConnectionStatusForTesting(true)
        await fulfillment(of: [syncedAfterReconnect], timeout: 1)

        XCTAssertEqual(visit.syncStatus, .synced)
        let attempts = await api.attemptCount(for: visit.id)
        XCTAssertEqual(attempts, 1)
    }

    func testSuccessfulSynchronizationMarksVisitSynced() async throws {
        let visit = makeVisit()
        let api = MockVisitAPI()
        let manager = SyncManager(modelContext: context, api: api, networkMonitor: networkMonitor)

        await manager.syncEligibleVisits()

        XCTAssertEqual(visit.syncStatus, .synced)
        let attempts = await api.attemptCount(for: visit.id)
        XCTAssertEqual(attempts, 1)
    }

    func testFailedSynchronizationRetriesAndThenSucceeds() async throws {
        let visit = makeVisit()
        let api = MockVisitAPI(behavior: .failOnce)
        let manager = SyncManager(modelContext: context, api: api, networkMonitor: networkMonitor)

        await manager.syncEligibleVisits()
        XCTAssertEqual(visit.syncStatus, .failed)
        XCTAssertEqual(visit.retryCount, 1)
        let storedVisit = try context.fetch(FetchDescriptor<Visit>()).first
        XCTAssertEqual(storedVisit?.syncStatus, .failed)

        await manager.retryFailedVisitsNow()
        XCTAssertEqual(visit.syncStatus, .synced)
        let attempts = await api.attemptCount(for: visit.id)
        XCTAssertEqual(attempts, 2)
    }

    func testConcurrentSyncRequestsUploadOnlyOnce() async throws {
        let visit = makeVisit()
        let api = MockVisitAPI()
        let manager = SyncManager(modelContext: context, api: api, networkMonitor: networkMonitor)

        async let first: Void = manager.syncEligibleVisits()
        async let second: Void = manager.syncEligibleVisits()
        _ = await (first, second)

        XCTAssertEqual(visit.syncStatus, .synced)
        let attempts = await api.attemptCount(for: visit.id)
        XCTAssertEqual(attempts, 1)
    }

    func testInterruptedUploadIsReturnedToPendingOnLaunchRecovery() throws {
        let visit = makeVisit()
        visit.syncStatus = .uploading
        try context.save()
        let manager = SyncManager(modelContext: context, api: MockVisitAPI(), networkMonitor: networkMonitor)

        try manager.recoverInterruptedUploads()

        XCTAssertEqual(visit.syncStatus, .pending)
        XCTAssertEqual(visit.lastSyncError, "Upload was interrupted and will be retried.")
    }

    @discardableResult
    private func makeVisit() -> Visit {
        let visit = Visit(shopName: "North Market", outcome: .completed)
        context.insert(visit)
        try! context.save()
        return visit
    }
}

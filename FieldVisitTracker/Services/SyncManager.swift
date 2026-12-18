import Combine
import Foundation
import SwiftData

@MainActor
final class SyncManager: ObservableObject {
    @Published private(set) var isSyncing = false

    private let modelContext: ModelContext
    private let api: any VisitUploading
    private let networkMonitor: NetworkMonitor

    init(modelContext: ModelContext, api: any VisitUploading, networkMonitor: NetworkMonitor) {
        self.modelContext = modelContext
        self.api = api
        self.networkMonitor = networkMonitor
    }

    func recoverInterruptedUploads() throws {
        let descriptor = FetchDescriptor<Visit>(predicate: #Predicate { $0.syncStatusRawValue == "uploading" })
        for visit in try modelContext.fetch(descriptor) {
            visit.syncStatus = .pending
            visit.lastSyncError = "Upload was interrupted and will be retried."
        }
        try modelContext.save()
    }

    func syncEligibleVisits() async {
        guard networkMonitor.isConnected, !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false }

        do {
            let now = Date.now
            let descriptor = FetchDescriptor<Visit>(sortBy: [SortDescriptor(\Visit.createdAt)])
            let visits = try modelContext.fetch(descriptor).filter { visit in
                switch visit.syncStatus {
                case .pending: return true
                case .failed: return visit.nextRetryAt.map { $0 <= now } ?? true
                case .uploading, .synced: return false
                }
            }
            for visit in visits {
                await upload(visit)
            }
        } catch {
            // A later sync trigger can safely try again. Individual records remain intact.
        }
    }

    func retryFailedVisitsNow() async {
        do {
            let descriptor = FetchDescriptor<Visit>(predicate: #Predicate { $0.syncStatusRawValue == "failed" })
            for visit in try modelContext.fetch(descriptor) {
                visit.nextRetryAt = .now
            }
            try modelContext.save()
        } catch {
            return
        }
        await syncEligibleVisits()
    }

    private func upload(_ visit: Visit) async {
        visit.syncStatus = .uploading
        visit.lastAttemptAt = .now
        do {
            try modelContext.save()
        } catch {
            visit.syncStatus = .failed
            visit.lastSyncError = "Could not prepare this visit for upload."
            return
        }

        let payload = VisitPayload(visit: visit)
        do {
            let serverIdentifier = try await api.upload(payload)
            visit.syncStatus = .synced
            visit.serverIdentifier = serverIdentifier
            visit.lastSyncError = nil
            visit.nextRetryAt = nil
            try modelContext.save()
        } catch {
            visit.syncStatus = .failed
            visit.retryCount += 1
            visit.lastSyncError = (error as? LocalizedError)?.errorDescription ?? "Upload failed."
            visit.nextRetryAt = Date.now.addingTimeInterval(retryDelay(for: visit.retryCount))
            try? modelContext.save()
        }
    }

    private func retryDelay(for retryCount: Int) -> TimeInterval {
        min(pow(2, Double(retryCount)) * 5, 300)
    }
}

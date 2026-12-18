import Foundation
import SwiftData

enum VisitOutcome: String, CaseIterable, Codable, Identifiable {
    case completed = "Completed"
    case noSale = "No Sale"
    case followUp = "Follow Up"

    var id: String { rawValue }
}

enum VisitSyncStatus: String, Codable {
    case pending
    case uploading
    case synced
    case failed

    var displayName: String {
        switch self {
        case .pending, .uploading: return "Pending"
        case .synced: return "Synced"
        case .failed: return "Failed"
        }
    }
}

@Model
final class Visit {
    @Attribute(.unique) var id: UUID
    var shopName: String
    var outcomeRawValue: String
    var note: String
    var createdAt: Date
    var syncStatusRawValue: String
    var retryCount: Int
    var lastAttemptAt: Date?
    var nextRetryAt: Date?
    var lastSyncError: String?
    var serverIdentifier: String?

    init(
        id: UUID = UUID(),
        shopName: String,
        outcome: VisitOutcome,
        note: String = "",
        createdAt: Date = .now
    ) {
        self.id = id
        self.shopName = shopName
        outcomeRawValue = outcome.rawValue
        self.note = note
        self.createdAt = createdAt
        syncStatusRawValue = VisitSyncStatus.pending.rawValue
        retryCount = 0
    }

    var outcome: VisitOutcome {
        VisitOutcome(rawValue: outcomeRawValue) ?? .completed
    }

    var syncStatus: VisitSyncStatus {
        get { VisitSyncStatus(rawValue: syncStatusRawValue) ?? .pending }
        set { syncStatusRawValue = newValue.rawValue }
    }
}

struct VisitPayload: Codable, Sendable, Equatable {
    let idempotencyKey: UUID
    let shopName: String
    let outcome: String
    let note: String
    let createdAt: Date

    init(visit: Visit) {
        idempotencyKey = visit.id
        shopName = visit.shopName
        outcome = visit.outcomeRawValue
        note = visit.note
        createdAt = visit.createdAt
    }
}

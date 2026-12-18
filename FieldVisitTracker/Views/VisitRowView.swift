import SwiftUI

struct VisitRowView: View {
    let visit: Visit
    let retry: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(visit.shopName).font(.headline)
                Text(visit.outcome.rawValue).foregroundStyle(.secondary)
                if !visit.note.isEmpty {
                    Text(visit.note).font(.subheadline).foregroundStyle(.secondary)
                }
                Text(visit.createdAt, style: .time)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 6) {
                Label(visit.syncStatus.displayName, systemImage: syncIcon)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(syncColor)
                if visit.syncStatus == .failed {
                    Button("Retry", action: retry).font(.caption)
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    private var syncIcon: String {
        switch visit.syncStatus {
        case .pending, .uploading: return "clock"
        case .synced: return "checkmark.circle.fill"
        case .failed: return "exclamationmark.triangle.fill"
        }
    }

    private var syncColor: Color {
        switch visit.syncStatus {
        case .pending, .uploading: return .orange
        case .synced: return .green
        case .failed: return .red
        }
    }
}

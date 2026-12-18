import Combine
import Foundation
import SwiftData

@MainActor
final class VisitsViewModel: ObservableObject {
    @Published var errorMessage: String?

    func saveVisit(
        shopName: String,
        outcome: VisitOutcome,
        note: String,
        in modelContext: ModelContext
    ) -> Bool {
        let trimmedShopName = shopName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedShopName.isEmpty else {
            errorMessage = "Enter a shop name."
            return false
        }
        guard trimmedShopName.count <= 100 else {
            errorMessage = "Shop names must be 100 characters or fewer."
            return false
        }
        guard trimmedNote.count <= 1_000 else {
            errorMessage = "Notes must be 1,000 characters or fewer."
            return false
        }

        let visit = Visit(shopName: trimmedShopName, outcome: outcome, note: trimmedNote)
        modelContext.insert(visit)
        do {
            try modelContext.save()
            errorMessage = nil
            return true
        } catch {
            modelContext.delete(visit)
            errorMessage = "The visit could not be saved. Please try again."
            return false
        }
    }
}

import Combine
import Foundation

@MainActor
final class AddVisitViewModel: ObservableObject {
    @Published var shopName = ""
    @Published var outcome: VisitOutcome = .completed
    @Published var note = ""

    var isFormValid: Bool {
        !shopName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        shopName.count <= 100 && note.count <= 1_000
    }
}

import SwiftData
import SwiftUI

struct AddVisitView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var environment: AppEnvironment
    @StateObject private var form = AddVisitViewModel()
    @StateObject private var visitsViewModel = VisitsViewModel()

    var body: some View {
        NavigationStack {
            Form {
                Section("Visit Details") {
                    TextField("Shop name", text: $form.shopName)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("shopNameField")
                    Picker("Outcome", selection: $form.outcome) {
                        ForEach(VisitOutcome.allCases) { outcome in
                            Text(outcome.rawValue).tag(outcome)
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("outcomePicker")
                }
                Section("Note") {
                    TextField("Optional note", text: $form.note, axis: .vertical)
                        .lineLimit(3 ... 6)
                }
                if let errorMessage = visitsViewModel.errorMessage {
                    Section {
                        Text(errorMessage).foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Add Visit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard visitsViewModel.saveVisit(
                            shopName: form.shopName,
                            outcome: form.outcome,
                            note: form.note,
                            in: modelContext
                        ) else { return }
                        dismiss()
                        Task { await environment.syncManager.syncEligibleVisits() }
                    }
                    .disabled(!form.isFormValid)
                    .accessibilityIdentifier("saveVisitButton")
                }
            }
        }
    }
}

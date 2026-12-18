import SwiftData
import SwiftUI

struct TodayVisitsView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Query(sort: \Visit.createdAt, order: .reverse) private var visits: [Visit]
    @State private var isPresentingAddVisit = false

    private var todayVisits: [Visit] {
        visits.filter { Calendar.current.isDateInToday($0.createdAt) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if todayVisits.isEmpty {
                    ContentUnavailableView(
                        "No Visits Today",
                        systemImage: "storefront",
                        description: Text("Tap Add Visit after meeting a shop.")
                    )
                } else {
                    List(todayVisits) { visit in
                        VisitRowView(visit: visit) {
                            Task { await environment.syncManager.retryFailedVisitsNow() }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Today’s Visits")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if environment.syncManager.isSyncing {
                        ProgressView()
                            .accessibilityLabel("Syncing visits")
                    } else {
                        Button("Retry Failed") {
                            Task { await environment.syncManager.retryFailedVisitsNow() }
                        }
                        .disabled(!visits.contains { $0.syncStatus == .failed })
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isPresentingAddVisit = true
                    } label: {
                        Label("Add Visit", systemImage: "plus")
                    }
                    .accessibilityIdentifier("addVisitButton")
                }
            }
            .sheet(isPresented: $isPresentingAddVisit) {
                AddVisitView()
            }
        }
    }
}

import SwiftUI

/// Every visit to one shop, newest first.
struct ShopHistoryView: View {
    let viewModel: TodayViewModel
    let shopID: UUID
    @State private var isLogging = false

    var body: some View {
        let shop = viewModel.shop(shopID)
        List {
            if let shop, let due = shop.followUpDue {
                Section("Follow-up") {
                    StatusBadge(text: viewModel.dueText(due),
                                systemImage: viewModel.isDue(due) ? "bell.fill" : "calendar",
                                tone: viewModel.isDue(due) ? .warning : .neutral)
                    Text("Log a new visit to clear it.").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            Section(shop.map { $0.area.isEmpty ? "Visits" : $0.area } ?? "Visits") {
                ForEach(viewModel.history(of: shopID)) {
                    VisitRow(visit: $0, status: viewModel.status(of: $0), showsDate: true)
                }
            }
        }
        .listSectionSpacing(Spacing.l)
        .contentMargins(.horizontal, Spacing.l, for: .scrollContent)
        .navigationTitle(shop?.name ?? "Shop")
        .bottomAction {
            Button { isLogging = true } label: { Label("Log visit here", systemImage: "plus") }
        }
        .sheet(isPresented: $isLogging) {
            LogVisitView(viewModel: viewModel.makeLogVisitViewModel(for: shop))
        }
    }
}

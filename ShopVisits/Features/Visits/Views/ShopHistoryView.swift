import SwiftUI

/// Every visit to one shop, newest first.
struct ShopHistoryView: View {
    let viewModel: TodayViewModel
    let shopID: UUID
    @State private var isLogging = false
    @State private var fixing: Visit?
    @State private var deleting: Visit?
    @Environment(\.dismiss) private var dismiss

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
            if let shop, shop.balancePaise != 0, viewModel.features.enabled.showsBalance {
                Section("Balance") {
                    Text(BalanceText.make(shop.balancePaise)).font(.headline)
                }
            }
            if let shop, !shop.contact.isEmpty, viewModel.features.enabled.contains(.contacts) {
                Section("Contact") { ContactRow(contact: shop.contact) }
            }
            Section(shop.map { $0.area.isEmpty ? "Visits" : $0.area } ?? "Visits") {
                ForEach(viewModel.history(of: shopID)) { visit in
                    VStack(alignment: .leading, spacing: Spacing.s) {
                        VisitRow(visit: visit, status: viewModel.status(of: visit), showsDate: true, showsSummary: false)
                        VisitDetails(visit: visit)
                        if visit.isRefused { refusedActions(visit) }
                    }
                    .task { await viewModel.loadPhotos(of: visit) }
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
        .sheet(item: $fixing) { LogVisitView(viewModel: viewModel.makeFixViewModel(for: $0)) }
        .alert("Delete this visit?", isPresented: Binding { deleting != nil } set: { if !$0 { deleting = nil } }, presenting: deleting) { visit in
            Button("Delete visit", role: .destructive) { viewModel.deleteRefused(visit) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("The server doesn't have it, so it will be gone, with its photos and any payment it records.")
        }
        // Its only visit was deleted, or turned out to be to another shop.
        .onChange(of: shop == nil) { if viewModel.shop(shopID) == nil { dismiss() } }
    }

    private func refusedActions(_ visit: Visit) -> some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text("The server won't accept this visit as it is. It is still safe on this phone.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            HStack(spacing: Spacing.m) {
                Button("Fix and send again", systemImage: "pencil") { fixing = visit }
                Spacer()
                Button("Delete visit", systemImage: "trash", role: .destructive) { deleting = visit }
                    .labelStyle(.iconOnly)
            }
            .buttonStyle(.bordered) // also keeps the two taps apart inside a list row
        }
    }
}

import SwiftUI

struct TodayView: View {
    @Bindable var viewModel: TodayViewModel
    let onSignOut: () -> Void
    /// Returns false if it couldn't be done.
    let onDeleteAccount: () async -> Bool
    @State private var sheet: Sheet?
    @State private var confirmSignOut = false
    @Environment(\.scenePhase) private var scenePhase

    private enum Sheet: Identifiable {
        case logVisit, settings, firstRun
        var id: Self { self }
    }

    var body: some View {
        NavigationStack {
            List {
                if viewModel.hasVisits {
                    Section {
                        SyncSummaryCard(synced: viewModel.syncedCount, total: viewModel.shownCount,
                                        isSyncing: viewModel.isSyncing, onSync: { viewModel.startSync() })
                    }
                }
                if !viewModel.followUps.isEmpty {
                    Section("Follow-ups") {
                        ForEach(viewModel.followUps) { shop in
                            if let due = shop.followUpDue {
                                NavigationLink(value: shop.id) {
                                    FollowUpRow(shop: shop, dueText: viewModel.dueText(due), isDue: viewModel.isDue(due))
                                }
                            }
                        }
                    }
                }
                if viewModel.features.enabled.contains(.target), viewModel.target != nil || viewModel.month.visits > 0 {
                    Section("This month") {
                        MonthProgressRow(progress: viewModel.month, target: viewModel.target, features: viewModel.features.enabled)
                    }
                }
                if viewModel.isEmpty {
                    placeholder.listRowBackground(Color.clear)
                }
                if !viewModel.todays.isEmpty {
                    Section("Today") {
                        ForEach(viewModel.todays) { visit in
                            NavigationLink(value: visit.shopID) {
                                VisitRow(visit: visit, status: viewModel.status(of: visit))
                            }
                        }
                    }
                }
                if !viewModel.earlierUnsynced.isEmpty {
                    Section("Earlier, not synced yet") {
                        ForEach(viewModel.earlierUnsynced) { visit in
                            NavigationLink(value: visit.shopID) {
                                VisitRow(visit: visit, status: viewModel.status(of: visit), showsDate: true)
                            }
                        }
                    }
                }
            }
            .listSectionSpacing(Spacing.l)
            .contentMargins(.horizontal, Spacing.l, for: .scrollContent)
            .navigationTitle("Today's visits")
            .navigationDestination(for: UUID.self) { ShopHistoryView(viewModel: viewModel, shopID: $0) }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { accountMenu }
            }
            .bottomAction {
                Button { sheet = .logVisit } label: { Label("Log visit", systemImage: "plus") }
            }
            .sheet(item: $sheet) { sheet in
                switch sheet {
                case .logVisit: LogVisitView(viewModel: viewModel.makeLogVisitViewModel())
                case .settings: SettingsView(viewModel: viewModel, isFirstRun: false, onDeleteAccount: onDeleteAccount)
                case .firstRun:
                    // However it is closed, the choices shown are the ones in use.
                    SettingsView(viewModel: viewModel, isFirstRun: true, onDeleteAccount: onDeleteAccount)
                        .onDisappear { viewModel.features.finishSetUp() }
                }
            }
            .onAppear { if !viewModel.features.isSetUp { sheet = .firstRun } }
            .alert("Sign out?", isPresented: $confirmSignOut) {
                Button("Sign out", role: .destructive, action: onSignOut)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Some visits haven't synced. They stay on this phone and sync when you sign in again.")
            }
        }
        .onChange(of: scenePhase, initial: true) {
            if scenePhase == .active { viewModel.appBecameActive() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)
            .receive(on: RunLoop.main)) { _ in viewModel.reload() }
        .task { await viewModel.syncWhenNetworkReturns() }
    }

    private var accountMenu: some View {
        Menu {
            Section(viewModel.user.email ?? viewModel.user.name) {
                if viewModel.isDemo {
                    Picker("Simulated signal", selection: $viewModel.signal) {
                        ForEach(SignalMode.allCases) { Text($0.rawValue).tag($0) }
                    }
                }
                Button("Settings", systemImage: "gearshape") { sheet = .settings }
                Button("Sign out", systemImage: "rectangle.portrait.and.arrow.right") {
                    if viewModel.unsyncedCount > 0 { confirmSignOut = true } else { onSignOut() }
                }
            }
        } label: {
            Label("Account", systemImage: "person.crop.circle")
        }
    }

    @ViewBuilder private var placeholder: some View {
        if viewModel.isEmpty {
            if viewModel.loadFailed {
                ContentUnavailableView {
                    Label("Couldn't load your visits", systemImage: "exclamationmark.triangle")
                } actions: {
                    Button("Try again") { viewModel.reload() }
                }
            } else {
                ContentUnavailableView(
                    "No visits yet today", systemImage: "storefront",
                    description: Text("Log your first one below. It works without signal.")
                )
            }
        }
    }
}

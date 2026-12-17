import Foundation
import SwiftData
import Testing
@testable import ShopVisits

@MainActor
struct ViewModelTests {
    private let container: ModelContainer
    private let store: VisitStore
    private let user = AppUser(id: "agent", name: "Agent", email: nil)
    private let engine: SyncEngine

    init() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).store")
        container = try ModelContainer(for: Visit.self, configurations: ModelConfiguration(url: url))
        store = VisitStore(container: container, ownerID: "agent")
        engine = SyncEngine(store: store, api: StubVisitAPI(latency: .zero) { .online })
    }

    @Test func formNeedsAShopNameAndAnOutcome() throws {
        let form = LogVisitViewModel(store: store) { _ in }
        form.shopName = "   "
        form.outcome = .noOrder
        #expect(!form.canSave)
        #expect(!form.save())
        #expect(try store.unsynced().isEmpty)

        form.shopName = " Corner Shop "
        #expect(form.save())
        #expect(try store.unsynced().map(\.shopName) == ["Corner Shop"])
    }

    @Test func formRefusesTextTheDatabaseWouldReject() {
        let form = LogVisitViewModel(store: store) { _ in }
        form.outcome = .noOrder
        form.shopName = String(repeating: "a", count: VisitLimits.shopName)
        #expect(form.canSave)
        form.shopName += "a"
        #expect(!form.canSave)
    }

    @Test func savedVisitAppearsInTodaysList() {
        let today = TodayViewModel(user: user, isDemo: true, store: store, engine: engine)
        #expect(today.isEmpty)
        let form = today.makeLogVisitViewModel()
        form.shopName = "Corner Shop"
        form.outcome = .orderPlaced
        #expect(form.save())
        #expect(today.todays.map(\.shopName) == ["Corner Shop"])
    }

    @Test func afterMidnightOnlyUnsyncedVisitsStayVisible() async throws {
        let synced = Visit(shopName: "Synced", outcome: .noOrder, note: "")
        try store.add(synced)
        try store.markSynced(synced)
        try store.add(Visit(shopName: "Stuck", outcome: .noOrder, note: ""))

        var now = Date.now
        let today = TodayViewModel(user: user, isDemo: true, store: store, engine: engine, now: { now })
        #expect(today.todays.count == 2)

        now = try #require(Calendar.current.date(byAdding: .day, value: 1, to: now))
        today.reload()
        #expect(today.todays.isEmpty)
        #expect(today.earlierUnsynced.map(\.shopName) == ["Stuck"])

        await engine.sync()
        #expect(today.isEmpty)
    }
}

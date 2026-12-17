import Foundation
import SwiftData
import Testing
@testable import ShopVisits

/// Drafts, refused visits, balance corrections, and photos kept on the server.
@MainActor
struct RecoveryTests {
    private let store: VisitStore
    private let userID = UUID().uuidString

    init() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).store")
        store = VisitStore(container: try ModelContainer(for: Visit.self, configurations: ModelConfiguration(url: url)), ownerID: userID)
    }

    private func today(_ api: any VisitAPI = StubVisitAPI(latency: .zero) { .online }) -> (TodayViewModel, SyncEngine) {
        let engine = SyncEngine(store: store, api: api, sleep: { _ in throw CancellationError() })
        return (TodayViewModel(user: AppUser(id: userID, name: "Agent", email: nil), isDemo: true, store: store, engine: engine), engine)
    }

    // MARK: Drafts

    @Test func aHalfTypedVisitComesBackUntilItIsSavedOrDiscarded() throws {
        let (today, _) = today()
        let form = today.makeLogVisitViewModel()
        form.shopName = "Corner Shop"
        form.outcome = .orderPlaced
        form.addItem(OrderItem(name: "Tea", quantity: 1, pricePaise: 120_00))
        form.items[0].quantity = 4
        form.contact.phone = "9876543210"
        form.keepDraft()

        let again = self.today().0.makeLogVisitViewModel() // after a relaunch
        #expect(again.isRestored)
        #expect(again.shopName == "Corner Shop" && again.orderTotal == 480_00 && again.contact.phone == "9876543210")
        #expect(again.save())
        again.keepDraft() // a late autosave must not bring it back
        #expect(!today.makeLogVisitViewModel().isRestored)

        // Each shop's own form has its own draft.
        today.reload()
        let shop = try #require(today.shops.first)
        let visit = today.makeLogVisitViewModel(for: shop)
        #expect(!visit.hasInput)
        visit.note = "Half"
        visit.keepDraft()
        #expect(!today.makeLogVisitViewModel().isRestored)
        #expect(today.makeLogVisitViewModel(for: shop).note == "Half")
        visit.close()
        #expect(!today.makeLogVisitViewModel(for: shop).isRestored)
    }

    @Test func draftsBelongToOneUser() {
        let (today, _) = today()
        let form = today.makeLogVisitViewModel()
        form.note = "Mine"
        form.keepDraft()
        #expect(DraftStore(ownerID: UUID().uuidString).load(shopID: nil) == nil)
        today.eraseFromPhone()
        #expect(DraftStore(ownerID: userID).load(shopID: nil) == nil)
    }

    // MARK: Refused visits

    @Test func aRefusedVisitWaitsForTheAgentAndCanBeFixed() async throws {
        let api = PickyAPI(refusing: "Bad")
        let (today, engine) = today(api)
        let bad = Visit(shopName: "Bad", outcome: .orderPlaced, note: "", items: [OrderItem(name: "Tea", quantity: 2, pricePaise: 100)],
                        collectedPaise: 50, adjustmentPaise: 1000, createdAt: .now.addingTimeInterval(-60))
        try store.add(bad, photos: [VisitPhoto(kind: .bill, jpeg: Data([1]))])
        today.reload()
        let when = bad.createdAt

        await engine.sync()
        #expect(today.status(of: bad) == .refused)
        #expect(today.refusedCount == 1 && !today.hasMoreToSend)
        await engine.sync()
        #expect(await api.attempts == 1) // not retried by itself
        await engine.sync(downloading: true)
        #expect(await api.attempts == 2) // but once when the app is opened

        let fix = today.makeFixViewModel(for: bad)
        #expect(fix.isFixing && fix.orderTotal == 200 && fix.collected == Money.typed(50) && fix.photos.count == 1)
        #expect(fix.balanceAfter == 1150) // not counted twice, and the correction is kept
        fix.shopName = "Good"
        #expect(fix.save())
        for _ in 0..<200 where today.unsyncedCount > 0 { try await Task.sleep(for: .milliseconds(10)) }
        let all = try store.all()
        #expect(all.map(\.shopName) == ["Good"])
        #expect(all.first?.createdAt == when)
        #expect(all.first?.adjustmentPaise == 1000)
        #expect(all.first?.isFullySynced == true)
    }

    @Test func onlyARefusedVisitCanBeDeleted() throws {
        let visit = Visit(shopName: "Corner Shop", outcome: .noOrder, note: "")
        try store.add(visit)
        let (today, _) = today()
        today.deleteRefused(visit)
        #expect(today.todays.count == 1)
        try store.markFailed(visit, refused: true)
        today.deleteRefused(visit)
        #expect(today.todays.isEmpty)
    }

    // MARK: Balances

    @Test func whatWasOwedBeforeCorrectsTheBalance() throws {
        let (today, _) = today()
        func visit(owed: String, collected: String = "") -> LogVisitViewModel {
            let form = today.makeLogVisitViewModel()
            form.shopName = "Corner Shop"
            form.outcome = .noOrder
            form.owedBefore = owed
            form.collected = collected
            return form
        }
        let first = visit(owed: "500", collected: "100") // a debt from before the app
        #expect(first.balanceAfter == 400_00)
        #expect(first.save())
        #expect(today.shops.first?.balancePaise == 400_00)

        #expect(visit(owed: "400").adjustmentNotice == nil) // already right
        #expect(visit(owed: "").save())
        #expect(today.shops.first?.balancePaise == 400_00)
        #expect(visit(owed: "350").save())
        #expect(today.shops.first?.balancePaise == 350_00)
        #expect(today.month.salesPaise == 0) // a correction is not a sale
        #expect(!visit(owed: "lots").canSave)
    }

    // MARK: Photos

    @Test func photosComeBackFromTheServer() async throws {
        let api = StubVisitAPI(latency: .zero) { .online }
        let visit = Visit(shopName: "Corner Shop", outcome: .noOrder, note: "")
        try store.add(visit, photos: [VisitPhoto(kind: .shelf, jpeg: Data([1, 2]))])
        let (today, engine) = today(api)
        try store.removePhotos(uploadedBefore: .distantFuture)
        #expect(visit.photoCount == 1) // never before they are uploaded
        await engine.sync()
        try store.removePhotos(uploadedBefore: .now.addingTimeInterval(-60))
        #expect(visit.photoCount == 1) // nor while they are recent
        try store.removePhotos(uploadedBefore: .distantFuture)
        #expect(visit.photoCount == 0 && visit.photos.isEmpty)

        await today.loadPhotos(of: visit)
        #expect(visit.photoCount == 1 && visit.photos.first?.jpeg == Data([1, 2]) && visit.photos.first?.kind == "Shelf")
        #expect(visit.isFullySynced)
    }

    // MARK: Background

    @Test func aBackgroundWakeUpSendsWithoutAScreen() async throws {
        let visit = Visit(shopName: "Corner Shop", outcome: .noOrder, note: "")
        try store.add(visit)
        let session = SessionViewModel(auth: OneUser(id: userID)) { _ in self.today().0 }
        await session.syncInBackground()
        #expect(visit.isFullySynced)
    }
}

/// Refuses visits to one shop, and takes the rest.
private actor PickyAPI: VisitAPI {
    private let refused: String
    private(set) var attempts = 0
    init(refusing name: String) { refused = name }
    func send(_ visit: VisitPayload) async throws {
        guard visit.shopName == refused else { return }
        attempts += 1
        throw VisitRefused()
    }
}

private struct OneUser: AuthService {
    let id: String
    let isDemo = true
    func users() -> AsyncStream<AppUser?> { AsyncStream { $0.yield(AppUser(id: id, name: "Agent", email: nil)) } }
    func signIn() async throws {}
    func signOut() async {}
    func deleteAccount() async throws {}
}

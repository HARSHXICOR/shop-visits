import Foundation
import SwiftData
import Testing
@testable import ShopVisits

@MainActor
struct ShopTests {
    private let store: VisitStore
    private let now = Date.now

    init() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).store")
        store = VisitStore(container: try ModelContainer(for: Visit.self, configurations: ModelConfiguration(url: url)), ownerID: "agent")
    }

    private func today(api: any VisitAPI = StubVisitAPI(latency: .zero) { .online }) -> (TodayViewModel, SyncEngine) {
        let engine = SyncEngine(store: store, api: api, sleep: { _ in throw CancellationError() })
        return (TodayViewModel(user: AppUser(id: "agent", name: "Agent", email: nil), isDemo: true, store: store, engine: engine), engine)
    }

    private func day(_ offset: Int) -> Date { Calendar.current.date(byAdding: .day, value: offset, to: now)! }

    @Test func sameShopHasOneIDHoweverItIsTyped() {
        let id = Shop.makeID(name: "Corner Shop", area: "")
        #expect(id == Shop.makeID(name: "  corner   SHOP ", area: " "))
        #expect(id != Shop.makeID(name: "Corner Shop", area: "MG Road"))
        // The database test checks this same value. If one side changes, a test fails.
        #expect(id.uuidString.lowercased() == "32d6ccd7-b0b6-692e-9b92-96d5ce7ef26e")
    }

    @Test func retypingAKnownShopLinksToItAndKeepsItsSpelling() throws {
        try store.add(Visit(shopName: "Corner Shop", outcome: .noOrder, note: ""))
        let (today, _) = today()
        let form = today.makeLogVisitViewModel()
        form.shopName = "corner"
        #expect(form.suggestions.map(\.name) == ["Corner Shop"])
        #expect(form.knownShop == nil)

        form.shopName = "corner shop "
        #expect(form.knownShop?.visitCount == 1)
        form.outcome = .orderPlaced
        #expect(form.save())
        #expect(today.shops.map(\.name) == ["Corner Shop"])
        #expect(today.shops.first?.visitCount == 2)
    }

    @Test func branchesWithTheSameNameStaySeparate() throws {
        try store.add(Visit(shopName: "Fresh Mart", shopArea: "MG Road", outcome: .noOrder, note: ""))
        try store.add(Visit(shopName: "Fresh Mart", shopArea: "Indiranagar", outcome: .noOrder, note: ""))
        let (today, _) = today()
        #expect(today.shops.count == 2)
        let form = today.makeLogVisitViewModel()
        form.shopName = "Fresh Mart"
        #expect(Set(form.suggestions.map(\.area)) == ["MG Road", "Indiranagar"])
    }

    @Test func editingAPickedShopsNameDropsItsArea() throws {
        try store.add(Visit(shopName: "Fresh Mart", shopArea: "MG Road", outcome: .noOrder, note: ""))
        let (today, _) = today()
        let form = today.makeLogVisitViewModel()
        form.choose(today.shops[0])
        #expect(form.shopArea == "MG Road")
        form.shopName = "Fresh Mar" // backspace
        #expect(form.shopArea.isEmpty)
        #expect(form.suggestions.map(\.name) == ["Fresh Mart"])

        form.shopArea = "Typed by hand"
        form.shopName = "Fresh"
        #expect(form.shopArea == "Typed by hand")
    }

    @Test func theFormOffersOpenFollowUpsBeforeAnythingIsTyped() throws {
        try store.add(Visit(shopName: "Waiting", outcome: .followUp, note: "", createdAt: day(-2)))
        try store.add(Visit(shopName: "Recent", outcome: .noOrder, note: ""))
        let (today, _) = today()
        let form = today.makeLogVisitViewModel()
        #expect(form.suggestions.map(\.name) == ["Waiting", "Recent"]) // follow-up first, though older

        form.choose(form.suggestions[0])
        form.outcome = .orderPlaced
        #expect(form.followUpNotice?.contains("clears it") == true)
        form.outcome = .followUp
        #expect(form.followUpNotice?.contains("moves it") == true)

        form.outcome = .orderPlaced
        #expect(form.save())
        #expect(today.followUps.isEmpty)
    }

    @Test func aFollowUpStaysOpenUntilTheShopIsVisitedAgain() throws {
        try store.add(Visit(shopName: "Corner Shop", outcome: .followUp, note: "",
                            followUpOn: DayString.make(from: day(-1)), createdAt: day(-3)))
        try store.add(Visit(shopName: "Later Shop", outcome: .followUp, note: "",
                            followUpOn: DayString.make(from: day(5)), createdAt: day(-2)))
        let (today, _) = today()
        #expect(today.followUps.map(\.name) == ["Corner Shop", "Later Shop"]) // most overdue first
        #expect(today.followUps.map { today.isDue($0.followUpDue!) } == [true, false])

        let form = today.makeLogVisitViewModel(for: today.followUps[0])
        form.outcome = .orderPlaced
        #expect(form.save())
        #expect(today.followUps.map(\.name) == ["Later Shop"])
        #expect(today.history(of: Shop.makeID(name: "Corner Shop", area: "")).count == 2)
    }

    @Test func aNewPhoneDownloadsShopsAndFollowUps() async throws {
        let visits = (0..<3).map { number in
            ReceivedVisit(visit: payload("Shop \(number)", outcome: .followUp), receivedAt: now.addingTimeInterval(Double(number)))
        }
        let (today, engine) = today(api: DownloadAPI(stored: visits, pageSize: 2))
        await engine.sync(downloading: true)
        #expect(today.followUps.count == 3)
        #expect(try store.unsynced().isEmpty)

        await engine.sync(downloading: true) // the overlap is fetched again
        #expect(try store.all().count == 3)
    }

    @Test func aDownloadSettlesAVisitWhoseReplyWasLost() async throws {
        let visit = Visit(shopName: "Corner Shop", outcome: .noOrder, note: "")
        try store.add(visit)
        let stored = ReceivedVisit(visit: VisitPayload(visit), receivedAt: now)
        let (_, engine) = today(api: DownloadAPI(stored: [stored], pageSize: 2, failsToSend: true))
        await engine.sync(downloading: true)
        #expect(visit.syncedAt != nil)
        #expect(try store.all().count == 1)
    }

    private func payload(_ name: String, outcome: Outcome) -> VisitPayload {
        let visit = Visit(shopName: name, outcome: outcome, note: "")
        visit.ownerID = "agent"
        return VisitPayload(visit)
    }
}

private struct DownloadAPI: VisitAPI {
    let stored: [ReceivedVisit]
    let pageSize: Int
    var failsToSend = false

    func send(_ visit: VisitPayload) async throws {
        if failsToSend { throw URLError(.networkConnectionLost) }
    }
    func visits(receivedSince date: Date, skipping offset: Int) async throws -> [ReceivedVisit] {
        Array(stored.filter { $0.receivedAt >= date }.dropFirst(offset).prefix(pageSize))
    }
}

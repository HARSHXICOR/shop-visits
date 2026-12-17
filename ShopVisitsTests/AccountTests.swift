import Foundation
import SwiftData
import Testing
@testable import ShopVisits

@MainActor
struct AccountTests {
    private let container: ModelContainer

    init() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).store")
        container = try ModelContainer(for: Visit.self, configurations: ModelConfiguration(url: url))
    }

    private func store(_ owner: String) -> VisitStore { VisitStore(container: container, ownerID: owner) }

    @Test func onePersonsVisitsAreNeverShownOrSentAsAnothers() async throws {
        let visit = Visit(shopName: "Ana's shop", outcome: .noOrder, note: "")
        try store("ana").add(visit)

        let api = StubVisitAPI(latency: .zero) { .online }
        await SyncEngine(store: store("ben"), api: api).sync()
        #expect(try store("ben").visits(since: .distantPast).isEmpty)
        #expect(await api.received.isEmpty)

        await SyncEngine(store: store("ana"), api: api).sync()
        #expect(await api.received[visit.id]?.ownerID == "ana")
    }

    @Test func signingOutStopsSyncingButKeepsTheVisit() async throws {
        let ana = store("ana")
        try ana.add(Visit(shopName: "Corner Shop", outcome: .noOrder, note: ""))
        let api = StubVisitAPI(latency: .zero) { .online }
        let engine = SyncEngine(store: ana, api: api)

        engine.stop()
        await engine.sync()
        #expect(await api.received.isEmpty)
        #expect(try ana.unsynced().count == 1)
    }

    @Test func onlyAChangeOfUserReplacesTheScreen() async throws {
        let auth = ScriptedAuth(events: [nil, .ana, .ana, .ben])
        var opened: [String] = []
        let session = SessionViewModel(auth: auth) { user in
            opened.append(user.id)
            let store = store(user.id)
            return TodayViewModel(user: user, isDemo: true, store: store,
                                  engine: SyncEngine(store: store, api: StubVisitAPI()))
        }
        await session.watchUser()
        #expect(opened == ["ana", "ben"]) // the repeat was a token refresh
    }
}

private extension AppUser {
    static let ana = AppUser(id: "ana", name: "Ana", email: nil)
    static let ben = AppUser(id: "ben", name: "Ben", email: nil)
}

private struct ScriptedAuth: AuthService {
    let events: [AppUser?]
    let isDemo = true
    func users() -> AsyncStream<AppUser?> {
        AsyncStream { continuation in
            events.forEach { continuation.yield($0) }
            continuation.finish()
        }
    }
    func signIn() async throws {}
    func signOut() async {}
}

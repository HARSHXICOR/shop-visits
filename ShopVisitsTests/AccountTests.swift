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
        #expect(try store("ben").all().isEmpty)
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

    @Test func deletingAnAccountClearsOnlyThatUser() async throws {
        let mine = UUID().uuidString // settings are kept per user
        try store("ben").add(Visit(shopName: "Ben's shop", outcome: .noOrder, note: ""))
        try store(mine).add(Visit(shopName: "My shop", outcome: .noOrder, note: ""), photos: [VisitPhoto(kind: .bill, jpeg: Data([1]))])
        for fails in [true, false] {
            let auth = ScriptedAuth(events: [AppUser(id: mine, name: "Me", email: nil)], failsToDelete: fails)
            let session = SessionViewModel(auth: auth) { user in
                let store = store(user.id)
                return TodayViewModel(user: user, isDemo: true, store: store,
                                      engine: SyncEngine(store: store, api: StubVisitAPI(latency: .zero) { .offline },
                                                         sleep: { _ in throw CancellationError() }))
            }
            await session.watchUser()
            FeatureSettings(userID: mine).finishSetUp()
            #expect(await session.deleteAccount() == !fails)
            #expect(try store(mine).all().count == (fails ? 1 : 0)) // nothing is lost if the server didn't answer
            #expect(FeatureSettings(userID: mine).isSetUp == fails)
            if case .signedOut = session.state { #expect(!fails) } else { #expect(fails) }
        }
        #expect(try container.mainContext.fetchCount(FetchDescriptor<VisitPhoto>()) == 0)
        #expect(try store("ben").all().count == 1)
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
    var failsToDelete = false
    let isDemo = true
    func users() -> AsyncStream<AppUser?> {
        AsyncStream { continuation in
            events.forEach { continuation.yield($0) }
            continuation.finish()
        }
    }
    func signIn() async throws {}
    func signOut() async {}
    func deleteAccount() async throws { if failsToDelete { throw URLError(.notConnectedToInternet) } }
}

import Foundation
import os
import SwiftData
import Testing
@testable import ShopVisits

@MainActor
struct SyncTests {
    // A real database file per test, not an in-memory one.
    private let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).store")
    private let store: VisitStore

    init() throws {
        store = try Self.open(url)
    }

    private static func open(_ url: URL) throws -> VisitStore {
        VisitStore(container: try ModelContainer(for: Visit.self, configurations: ModelConfiguration(url: url)), ownerID: "agent")
    }

    private func addVisit(_ name: String = "Corner Shop") throws -> Visit {
        let visit = Visit(shopName: name, outcome: .orderPlaced, note: "")
        try store.add(visit)
        return visit
    }

    /// An engine whose automatic retry never fires, for testing one pass at a time.
    private func engine(_ api: any VisitAPI) -> SyncEngine {
        SyncEngine(store: store, api: api, sleep: { _ in throw CancellationError() })
    }

    @Test func savedVisitIsStillThereWhenTheDatabaseIsReopened() throws {
        let visit = try addVisit()
        let reopened = try Self.open(url)
        #expect(try reopened.unsynced().map(\.id) == [visit.id])
    }

    @Test func failedVisitStaysUnsyncedThenSyncsWhenSignalReturns() async throws {
        let mode = OSAllocatedUnfairLock(initialState: SignalMode.offline)
        let api = StubVisitAPI(latency: .zero) { mode.withLock { $0 } }
        let engine = engine(api)
        let visit = try addVisit()

        await engine.sync()
        #expect(visit.syncedAt == nil)
        #expect(visit.failedAttempts == 1)

        mode.withLock { $0 = .online }
        await engine.sync()
        #expect(visit.syncedAt != nil)
        #expect(await api.received.keys.contains(visit.id))
    }

    @Test func retriesByItselfWithGrowingDelays() async throws {
        let api = ScriptedAPI(failFirst: 3)
        let delays = OSAllocatedUnfairLock(initialState: [Duration]())
        let engine = SyncEngine(store: store, api: api, sleep: { delay in delays.withLock { $0.append(delay) } })
        let visit = try addVisit()

        await engine.sync() // only called once; the engine does the rest
        for _ in 0..<500 where visit.syncedAt == nil { try await Task.sleep(for: .milliseconds(10)) }

        #expect(visit.syncedAt != nil)
        #expect(delays.withLock { $0 } == [.seconds(2), .seconds(4), .seconds(8)])
        #expect(SyncEngine.retryDelay(failures: 100) == .seconds(60))
    }

    @Test func lostReplyResendsTheSameVisitWithoutDuplicatingIt() async throws {
        let api = StubVisitAPI(latency: .zero) { .flaky }
        let engine = engine(api)
        let visit = try addVisit()

        await engine.sync()
        #expect(visit.syncedAt == nil)
        #expect(await api.received.count == 1) // the server has it; the phone doesn't know

        await engine.sync()
        #expect(visit.syncedAt != nil)
        #expect(await api.received.count == 1)
    }

    @Test func oneFailingVisitDoesNotBlockTheOthers() async throws {
        let first = try addVisit("First")
        let second = try addVisit("Second")
        await engine(ScriptedAPI(failFirst: 1)).sync()
        #expect(first.syncedAt == nil)
        #expect(second.syncedAt != nil)
    }

    @Test func visitSavedDuringASyncIsSentToo() async throws {
        let api = GatedAPI()
        let engine = engine(api)
        _ = try addVisit("First")

        let running = Task { await engine.sync() }
        await api.waitUntilSending()
        let late = try addVisit("Late")
        await engine.sync() // returns at once: a sync is already running
        #expect(late.syncedAt == nil)

        await api.open()
        await running.value
        #expect(late.syncedAt != nil)
        #expect(await api.sent.count == 2) // each visit sent exactly once
    }
}

extension VisitAPI {
    /// Most test servers have nothing to download.
    func visits(receivedSince date: Date, skipping offset: Int) async throws -> [ReceivedVisit] { [] }
    func send(_ photo: PhotoPayload) async throws {}
    func photos(ownerID: String, visitID: UUID) async throws -> [PhotoPayload] { [] }
    func target(month: String) async throws -> MonthlyTarget? { nil }
}

private actor ScriptedAPI: VisitAPI {
    private var failuresLeft: Int
    init(failFirst: Int) { failuresLeft = failFirst }

    func send(_ visit: VisitPayload) async throws {
        guard failuresLeft == 0 else {
            failuresLeft -= 1
            throw URLError(.timedOut)
        }
    }
}

/// Holds every request until `open()` is called.
private actor GatedAPI: VisitAPI {
    private(set) var sent: [UUID] = []
    private var isOpen = false

    func send(_ visit: VisitPayload) async throws {
        sent.append(visit.id)
        while !isOpen { try await Task.sleep(for: .milliseconds(5)) }
    }
    func waitUntilSending() async { while sent.isEmpty { try? await Task.sleep(for: .milliseconds(5)) } }
    func open() { isOpen = true }
}

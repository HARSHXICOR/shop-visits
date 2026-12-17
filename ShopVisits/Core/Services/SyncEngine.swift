import Foundation
import Observation

/// Sends unsynced visits, and keeps trying until the server has them all.
@MainActor
@Observable
final class SyncEngine {
    private(set) var isSyncing = false
    /// Held in memory only, so a crash mid-send leaves the visit simply unsynced.
    private(set) var sendingID: UUID?

    @ObservationIgnored private let store: VisitStore
    @ObservationIgnored private let api: any VisitAPI
    @ObservationIgnored private let sleep: @Sendable (Duration) async throws -> Void
    @ObservationIgnored private var isStopped = false
    @ObservationIgnored private var syncAgain = false
    @ObservationIgnored private var failuresInARow = 0
    @ObservationIgnored private var retryTask: Task<Void, Never>?

    init(store: VisitStore, api: any VisitAPI,
         sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }) {
        self.store = store
        self.api = api
        self.sleep = sleep
    }

    /// Safe to call at any time. A call during a sync queues one more pass, so a
    /// visit saved halfway through is not missed.
    func sync() async {
        guard !isStopped else { return }
        guard !isSyncing else {
            syncAgain = true
            return
        }
        isSyncing = true
        retryTask?.cancel()
        retryTask = nil

        var everythingSent: Bool
        repeat {
            syncAgain = false
            everythingSent = await sendUnsynced()
        } while syncAgain

        isSyncing = false
        guard !isStopped else { return }
        if everythingSent {
            failuresInARow = 0
        } else {
            failuresInARow += 1
            scheduleRetry(after: Self.retryDelay(failures: failuresInARow))
        }
    }

    /// Called when the user signs out. Unsent visits stay on the phone.
    func stop() {
        isStopped = true
        retryTask?.cancel()
        retryTask = nil
    }

    /// 2, 4, 8, 16, 32, then every 60 seconds.
    static func retryDelay(failures: Int) -> Duration {
        .seconds(failures > 5 ? 60 : 1 << max(failures, 1))
    }

    /// Tries each visit once. One failure does not hold up the others.
    private func sendUnsynced() async -> Bool {
        defer { sendingID = nil }
        do {
            var everythingSent = true
            for visit in try store.unsynced() {
                guard !isStopped else { return false }
                sendingID = visit.id
                do {
                    try await api.send(VisitPayload(visit))
                } catch {
                    try store.markFailed(visit)
                    everythingSent = false
                    continue
                }
                try store.markSynced(visit)
            }
            return everythingSent
        } catch {
            // The database failed, not the network. Nothing was marked as
            // synced, so a later pass will pick it up.
            return false
        }
    }

    private func scheduleRetry(after delay: Duration) {
        retryTask = Task { [weak self, sleep] in
            do { try await sleep(delay) } catch { return }
            guard let self, !Task.isCancelled else { return }
            // Forget this task first: sync() cancels retryTask, which is us.
            self.retryTask = nil
            await self.sync()
        }
    }
}

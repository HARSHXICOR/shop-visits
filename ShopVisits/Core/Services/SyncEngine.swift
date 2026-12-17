import Foundation
import Observation

/// Sends unsynced visits and downloads new ones, and keeps trying until both work.
@MainActor
@Observable
final class SyncEngine {
    private(set) var isSyncing = false
    /// Held in memory only, so a crash mid-send leaves the visit simply unsynced.
    private(set) var sendingID: UUID?

    /// Called after a download adds or updates visits.
    @ObservationIgnored var onDownload: () -> Void = {}
    /// Called when the server answers about this month's target, even with none.
    @ObservationIgnored var onTarget: (MonthlyTarget?) -> Void = { _ in }

    @ObservationIgnored private let store: VisitStore
    @ObservationIgnored private let api: any VisitAPI
    @ObservationIgnored private let sleep: @Sendable (Duration) async throws -> Void
    @ObservationIgnored private var isStopped = false
    @ObservationIgnored private var wantsDownload = false
    @ObservationIgnored private var syncAgain = false
    @ObservationIgnored private var wantsRefused = false
    @ObservationIgnored private var photosChecked: Set<UUID> = []
    @ObservationIgnored private var failuresInARow = 0
    @ObservationIgnored private var retryTask: Task<Void, Never>?

    init(store: VisitStore, api: any VisitAPI,
         sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }) {
        self.store = store
        self.api = api
        self.sleep = sleep
    }

    /// Safe to call at any time. A call during a sync queues one more pass, so a
    /// visit saved halfway through is not missed. A failed download is retried too.
    func sync(downloading: Bool = false) async {
        guard !isStopped else { return }
        if downloading {
            wantsDownload = true
            wantsRefused = true // once each time the app opens, in case the server was put right
        }
        guard !isSyncing else {
            syncAgain = true
            return
        }
        isSyncing = true
        retryTask?.cancel()
        retryTask = nil

        var finished: Bool
        repeat {
            syncAgain = false
            finished = await sendUnsynced()
            finished = await sendPhotos() && finished
            if wantsDownload {
                wantsDownload = await !download()
                finished = finished && !wantsDownload
            }
        } while syncAgain && !isStopped

        isSyncing = false
        guard !isStopped else { return }
        if finished {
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

    /// Returns once nothing is being sent.
    func pause() async {
        stop()
        await waitUntilIdle()
    }

    func waitUntilIdle() async {
        while isSyncing { try? await Task.sleep(for: .milliseconds(50)) }
    }

    func resume() async {
        isStopped = false
        await sync()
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
            let visits = try store.unsynced(includingRefused: wantsRefused)
            wantsRefused = false
            for visit in visits {
                guard !isStopped else { return false }
                sendingID = visit.id
                do {
                    try await api.send(VisitPayload(visit))
                } catch is VisitRefused {
                    try store.markFailed(visit, refused: true) // waits for the agent, not for a retry
                    continue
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

    /// After the visits, so a large photo never holds up a visit.
    private func sendPhotos() async -> Bool {
        do {
            var everythingSent = true
            for photo in try store.unsyncedPhotos() {
                guard !isStopped else { return false }
                guard let visit = photo.visit else { continue }
                do {
                    try await api.send(PhotoPayload(id: photo.id, ownerID: photo.ownerID, visitID: visit.id,
                                                    kind: photo.kind, jpeg: photo.jpeg))
                } catch {
                    everythingSent = false
                    continue
                }
                try store.markSynced(photo)
            }
            return everythingSent
        } catch {
            return false
        }
    }

    /// Photos taken on another phone, or cleared from this one. Fetched only when
    /// the visit is looked at, and checked once each time the app runs.
    func downloadPhotos(of visit: Visit) async {
        guard !isStopped, visit.mayHavePhotosOnServer, photosChecked.insert(visit.id).inserted else { return }
        do {
            let photos = try await api.photos(ownerID: visit.ownerID, visitID: visit.id)
            // None yet may mean the other phone hasn't uploaded them, so ask again another time.
            guard !isStopped, !photos.isEmpty else { return }
            try store.addDownloadedPhotos(photos, to: visit)
        } catch {
            photosChecked.remove(visit.id)
        }
    }

    private func download() async -> Bool {
        do {
            // Overlaps a little, in case two phones' visits were saved out of order.
            let since = try store.lastReceived()?.addingTimeInterval(-300) ?? .distantPast
            var count = 0
            while true {
                let page = try await api.visits(receivedSince: since, skipping: count)
                guard !isStopped else { return false }
                guard !page.isEmpty else { break }
                try store.addDownloaded(page)
                count += page.count
            }
            if count > 0 { onDownload() }
            let target = try await api.target(month: DayString.month(of: .now))
            guard !isStopped else { return false }
            onTarget(target)
            return true
        } catch {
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

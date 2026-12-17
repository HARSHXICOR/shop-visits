import Foundation
import Network
import Observation

@MainActor
@Observable
final class TodayViewModel {
    private(set) var loadFailed = false
    var signal = SignalMode.current {
        didSet {
            UserDefaults.standard.set(signal.rawValue, forKey: SignalMode.key)
            startSync()
        }
    }

    let user: AppUser
    let isDemo: Bool

    private var visits: [Visit] = []
    private var day = Date.distantPast
    private let store: VisitStore
    private let engine: SyncEngine
    @ObservationIgnored private let now: () -> Date

    init(user: AppUser, isDemo: Bool, store: VisitStore, engine: SyncEngine, now: @escaping () -> Date = { .now }) {
        self.user = user
        self.isDemo = isDemo
        self.store = store
        self.engine = engine
        self.now = now
        reload()
    }

    var todays: [Visit] { visits.filter { $0.createdAt >= day } }
    var earlierUnsynced: [Visit] { visits.filter { $0.createdAt < day && $0.syncedAt == nil } }
    var unsyncedCount: Int { visits.count { $0.syncedAt == nil } }
    var shownCount: Int { todays.count + earlierUnsynced.count }
    var syncedCount: Int { shownCount - unsyncedCount }
    var isEmpty: Bool { shownCount == 0 }
    var isSyncing: Bool { engine.isSyncing }

    func status(of visit: Visit) -> SyncStatus {
        if visit.syncedAt != nil { return .synced }
        if engine.sendingID == visit.id { return .sending }
        return visit.failedAttempts > 0 ? .retrying : .waiting
    }

    /// Reads the list again and works out which day "today" is. Changes to a
    /// visit's sync status show up without this.
    func reload() {
        day = Calendar.current.startOfDay(for: now())
        do {
            visits = try store.visits(since: day)
            loadFailed = false
        } catch {
            loadFailed = true
        }
    }

    func appBecameActive() {
        reload()
        startSync()
    }

    func startSync() {
        Task { await engine.sync() }
    }

    /// Called when the user signs out.
    func stop() {
        engine.stop()
    }

    func syncWhenNetworkReturns() async {
        for await path in NWPathMonitor() where path.status == .satisfied {
            startSync()
        }
    }

    func makeLogVisitViewModel() -> LogVisitViewModel {
        LogVisitViewModel(store: store) { [weak self] in
            self?.reload()
            self?.startSync()
        }
    }
}

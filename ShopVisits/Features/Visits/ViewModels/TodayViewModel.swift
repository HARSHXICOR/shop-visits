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

    /// Today's visits and any older unsynced ones.
    private var visits: [Visit] = []
    private var visitsByShop: [UUID: [Visit]] = [:]
    private(set) var shops: [Shop] = []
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
        engine.onDownload = { [weak self] in self?.reload() }
    }

    var todays: [Visit] { visits.filter { $0.createdAt >= day } }
    var earlierUnsynced: [Visit] { visits.filter { $0.createdAt < day && $0.syncedAt == nil } }
    var unsyncedCount: Int { visits.count { $0.syncedAt == nil } }
    var shownCount: Int { todays.count + earlierUnsynced.count }
    var syncedCount: Int { shownCount - unsyncedCount }
    var isEmpty: Bool { shownCount == 0 && followUps.isEmpty }
    var hasVisits: Bool { shownCount > 0 }
    /// Shops to go back to, soonest first.
    var followUps: [Shop] {
        shops.filter { $0.followUpDue != nil }.sorted { $0.followUpDue! < $1.followUpDue! }
    }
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
            let all = try store.all()
            visits = all.filter { $0.createdAt >= day || $0.syncedAt == nil }
            visitsByShop = Dictionary(grouping: all, by: \.shopID)
            shops = visitsByShop.values.compactMap(Shop.init).sorted { $0.lastVisit > $1.lastVisit }
            loadFailed = false
        } catch {
            loadFailed = true
        }
    }

    func appBecameActive() {
        reload()
        startSync(downloading: true)
    }

    func startSync(downloading: Bool = false) {
        Task { await engine.sync(downloading: downloading) }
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

    func shop(_ id: UUID) -> Shop? { shops.first { $0.id == id } }
    func history(of shopID: UUID) -> [Visit] { visitsByShop[shopID] ?? [] }

    func dueText(_ due: Date) -> String { FollowUp.text(due: due, today: day) }
    func isDue(_ due: Date) -> Bool { due <= day }

    func makeLogVisitViewModel(for shop: Shop? = nil) -> LogVisitViewModel {
        LogVisitViewModel(store: store, shops: shops, shop: shop, today: day) { [weak self] in
            self?.reload()
            self?.startSync()
        }
    }
}

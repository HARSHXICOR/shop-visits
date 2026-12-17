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
    let features: FeatureSettings

    /// Today's visits and any older unsynced ones.
    private var visits: [Visit] = []
    private var visitsByShop: [UUID: [Visit]] = [:]
    private(set) var shops: [Shop] = []
    private(set) var month = MonthProgress(since: .distantFuture)
    private(set) var target: MonthlyTarget?
    private var day = Date.distantPast
    private let store: VisitStore
    private let engine: SyncEngine
    private let reminders: (any ReminderScheduling)?
    private let targets: TargetCache
    @ObservationIgnored private let now: () -> Date

    init(user: AppUser, isDemo: Bool, store: VisitStore, engine: SyncEngine,
         reminders: (any ReminderScheduling)? = nil, features: FeatureSettings? = nil,
         now: @escaping () -> Date = { .now }) {
        self.user = user
        self.isDemo = isDemo
        self.store = store
        self.engine = engine
        self.reminders = reminders
        self.features = features ?? FeatureSettings(userID: user.id)
        targets = TargetCache(ownerID: user.id)
        self.now = now
        reload()
        engine.onDownload = { [weak self] in self?.reload() }
        engine.onTarget = { [weak self] target in
            self?.targets.save(target)
            self?.target = target
        }
    }

    var todays: [Visit] { visits.filter { $0.createdAt >= day } }
    var earlierUnsynced: [Visit] { visits.filter { $0.createdAt < day && !$0.isFullySynced } }
    var unsyncedCount: Int { visits.count { !$0.isFullySynced } }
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
        if visit.syncedAt != nil { return visit.isFullySynced ? .synced : .sendingPhotos }
        if engine.sendingID == visit.id { return .sending }
        return visit.failedAttempts > 0 ? .retrying : .waiting
    }

    /// Reads the list again and works out which day "today" is. Changes to a
    /// visit's sync status show up without this.
    func reload(askingForReminders: Bool = false) {
        day = Calendar.current.startOfDay(for: now())
        do {
            let all = try store.all()
            visits = all.filter { $0.createdAt >= day || !$0.isFullySynced }
            visitsByShop = Dictionary(grouping: all, by: \.shopID)
            shops = visitsByShop.values.compactMap(Shop.init).sorted { $0.lastVisit > $1.lastVisit }
            month = MonthProgress(visits: all, since: DayString.startOfMonth(day))
            target = targets.load(month: DayString.month(of: day))
            loadFailed = false
            let plan = features.enabled.contains(.reminders) ? Reminder.plan(for: shops, now: now()) : []
            reminders?.replace(with: plan, asking: askingForReminders)
        } catch {
            loadFailed = true
        }
    }

    func setFeature(_ feature: Feature, on isOn: Bool) {
        features.set(feature, on: isOn)
        // Reminders are the only one that does something outside the app.
        if feature == .reminders { reload(askingForReminders: isOn) }
    }

    func notificationsDenied() async -> Bool { await reminders?.isDenied() ?? false }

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
        reminders?.replace(with: [], asking: false) // they name this user's shops
    }

    func pauseSync() async { await engine.pause() }
    func resumeSync() { Task { await engine.resume() } }

    /// Once the account is gone. Other users' visits on this phone stay.
    func eraseFromPhone() {
        visits = []
        visitsByShop = [:]
        shops = []
        // If this fails the visits stay hidden, as nobody can sign in as this user.
        try? store.deleteEverything()
        targets.save(nil)
        features.forget()
    }

    func syncWhenNetworkReturns() async {
        for await path in NWPathMonitor() where path.status == .satisfied {
            startSync()
        }
    }

    func shop(_ id: UUID) -> Shop? { shops.first { $0.id == id } }
    func history(of shopID: UUID) -> [Visit] { visitsByShop[shopID] ?? [] }

    /// The items ordered most recently, each once, at its latest price.
    private var pastItems: [OrderItem] {
        let orders = visitsByShop.values.joined().filter { $0.outcome == Outcome.orderPlaced.rawValue }
            .sorted { $0.createdAt > $1.createdAt }.prefix(100)
        var seen = Set<String>()
        return Array(orders.flatMap(\.items).filter { seen.insert($0.name.lowercased()).inserted }.prefix(12))
    }

    func dueText(_ due: Date) -> String { FollowUp.text(due: due, today: day) }
    func isDue(_ due: Date) -> Bool { due <= day }

    func makeLogVisitViewModel(for shop: Shop? = nil) -> LogVisitViewModel {
        LogVisitViewModel(store: store, shops: shops, shop: shop, pastItems: pastItems,
                          features: features.enabled, today: day) { [weak self] outcome in
            // Asked here, where it is clear what the reminder is for.
            self?.reload(askingForReminders: outcome == .followUp)
            self?.startSync()
        }
    }
}

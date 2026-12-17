import Foundation

/// The last target the server gave, so it still shows without signal.
struct TargetCache {
    let ownerID: String
    var defaults = UserDefaults.standard
    private var key: String { "target-\(ownerID)" }

    func load(month: String) -> MonthlyTarget? {
        guard let data = defaults.data(forKey: key),
              let target = try? JSONDecoder().decode(MonthlyTarget.self, from: data) else { return nil }
        return target.month == month ? target : nil
    }

    func save(_ target: MonthlyTarget?) {
        defaults.set(target.flatMap { try? JSONEncoder().encode($0) }, forKey: key)
    }
}

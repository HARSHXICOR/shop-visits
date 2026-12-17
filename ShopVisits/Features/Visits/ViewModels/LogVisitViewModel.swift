import Foundation
import Observation

@MainActor
@Observable
final class LogVisitViewModel {
    var shopName = "" {
        didSet { forgetChosenAreaIfNameChanged() }
    }
    var shopArea = ""
    var outcome: Outcome?
    var note = ""
    var followUpOn: Date
    var saveFailed = false

    let today: Date
    /// True when the form was opened for a particular shop.
    let isShopFixed: Bool
    private let store: VisitStore
    private let shops: [Shop]
    private var chosenShop: Shop?
    private let onSaved: () -> Void

    init(store: VisitStore, shops: [Shop] = [], shop: Shop? = nil,
         today: Date = Calendar.current.startOfDay(for: .now), onSaved: @escaping () -> Void) {
        self.store = store
        self.shops = shops
        self.today = today
        self.onSaved = onSaved
        isShopFixed = shop != nil
        followUpOn = Calendar.current.date(byAdding: .day, value: 1, to: today) ?? today
        if let shop { choose(shop) }
    }

    /// The shop already on record with this name and area, if there is one.
    var knownShop: Shop? {
        let id = Shop.makeID(name: shopName, area: shopArea)
        return shops.first { $0.id == id }
    }

    /// Shops the agent may mean: open follow-ups first, soonest first, then the
    /// most recently visited. Narrowed down as a name is typed. Branches with
    /// the same name are all listed, so the right one can be picked.
    var suggestions: [Shop] {
        guard !isShopFixed else { return [] }
        let name = shopName.trimmed
        let known = knownShop?.id
        let matches = shops.filter { $0.id != known && (name.isEmpty || $0.name.localizedStandardContains(name)) }
        let followUps = matches.filter { $0.followUpDue != nil }.sorted { $0.followUpDue! < $1.followUpDue! }
        return Array((followUps + matches.filter { $0.followUpDue == nil }).prefix(3)) // more would push Outcome off the screen
    }

    /// What saving will do to the chosen shop's open follow-up, if it has one.
    var followUpNotice: String? {
        guard let due = knownShop?.followUpDue else { return nil }
        let action = outcome == .followUp ? "Saving moves it to the new date." : "Saving this visit clears it."
        return "Follow-up: \(FollowUp.text(due: due, today: today)). \(action)"
    }

    func choose(_ shop: Shop) {
        chosenShop = nil
        shopName = shop.name
        shopArea = shop.area
        chosenShop = shop
    }

    /// Editing the name after picking a shop means a different shop, so the
    /// picked shop's area must not carry over. An area typed by hand is kept.
    private func forgetChosenAreaIfNameChanged() {
        guard let chosenShop, shopName != chosenShop.name else { return }
        if shopArea == chosenShop.area { shopArea = "" }
        self.chosenShop = nil
    }

    var canSave: Bool { !shopName.trimmed.isEmpty && outcome != nil && tooLongMessage == nil }
    var hasInput: Bool {
        outcome != nil || !note.isEmpty || (!isShopFixed && !(shopName.isEmpty && shopArea.isEmpty))
    }

    var tooLongMessage: String? {
        // Counted the way Postgres counts, where one emoji can be several characters.
        if shopName.trimmed.unicodeScalars.count > VisitLimits.shopName {
            return "Keep the shop name under \(VisitLimits.shopName) characters."
        }
        if shopArea.trimmed.unicodeScalars.count > VisitLimits.shopArea {
            return "Keep the area under \(VisitLimits.shopArea) characters."
        }
        if note.trimmed.unicodeScalars.count > VisitLimits.note {
            return "Keep the note under \(VisitLimits.note) characters."
        }
        return nil
    }

    /// Returns true only once the visit is on disk, so the form knows it can close.
    func save() -> Bool {
        guard canSave, let outcome else { return false }
        do {
            // A known shop keeps its first spelling.
            try store.add(Visit(
                shopName: knownShop?.name ?? shopName.trimmed,
                shopArea: knownShop?.area ?? shopArea.trimmed,
                outcome: outcome,
                note: note.trimmed,
                followUpOn: DayString.make(from: followUpOn)
            ))
        } catch {
            saveFailed = true
            return false
        }
        onSaved()
        return true
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

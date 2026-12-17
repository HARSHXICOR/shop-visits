import Foundation
import Observation

@MainActor
@Observable
final class LogVisitViewModel {
    var shopName = "" {
        didSet {
            forgetChosenAreaIfNameChanged()
            showKnownContact()
        }
    }
    var shopArea = "" {
        didSet { showKnownContact() }
    }
    var outcome: Outcome?
    var note = ""
    var followUpOn: Date
    var saveFailed = false
    var items: [ItemDraft] = []
    var collected = ""
    /// Typed only if the balance on record is missing or wrong.
    var owedBefore = ""
    var stockNote = ""
    var competitorNote = ""
    var contact = ShopContact()
    private(set) var photos: [PhotoDraft] = []
    private(set) var photosLoading = 0
    var photoFailed = false

    let today: Date
    /// True when the form was opened for a particular shop.
    let isShopFixed: Bool
    private let store: VisitStore
    private let shops: [Shop]
    private var chosenShop: Shop?
    /// What the contact fields were last filled with, to tell whether they were edited.
    private var filledContact = ShopContact()
    /// Items ordered before, at their latest price, to add with one tap.
    let pastItems: [OrderItem]
    /// The optional parts of the form to show.
    let features: Set<Feature>
    private let drafts: DraftStore?
    private let draftShopID: UUID?
    /// The form opened with what was typed before the app closed.
    private(set) var isRestored = false
    private var isClosed = false
    /// The refused visit being put right, if that is what this form is for.
    private let refused: Visit?
    var isFixing: Bool { refused != nil }
    private let onSaved: (Outcome) -> Void

    init(store: VisitStore, shops: [Shop] = [], shop: Shop? = nil, pastItems: [OrderItem] = [],
         features: Set<Feature> = Set(Feature.allCases),
         drafts: DraftStore? = nil, fixing refused: Visit? = nil,
         today: Date = Calendar.current.startOfDay(for: .now), onSaved: @escaping (Outcome) -> Void) {
        self.store = store
        self.shops = shops
        self.pastItems = pastItems
        self.features = features
        self.today = today
        self.onSaved = onSaved
        isShopFixed = shop != nil
        followUpOn = Calendar.current.date(byAdding: .day, value: 1, to: today) ?? today
        self.drafts = drafts
        self.refused = refused
        draftShopID = shop?.id
        if let shop { choose(shop) }
        if let refused {
            fill(from: VisitDraft(refused, followUpOn: followUpOn))
            let owed = recordedBalance + refused.adjustmentPaise
            if refused.adjustmentPaise != 0 && owed >= 0 { owedBefore = Money.typed(owed) }
        } else if let draft = drafts?.load(shopID: draftShopID) {
            fill(from: draft)
            isRestored = hasInput
        }
    }

    // MARK: Drafts

    private var draft: VisitDraft {
        VisitDraft(shopName: shopName, shopArea: shopArea, outcome: outcome?.rawValue, note: note, followUpOn: followUpOn,
                   items: items, collected: collected, owedBefore: owedBefore, stockNote: stockNote,
                   competitorNote: competitorNote, contact: contact, photos: photos)
    }

    private func fill(from draft: VisitDraft) {
        if !isShopFixed {
            shopName = draft.shopName
            shopArea = draft.shopArea
        }
        outcome = draft.outcome.flatMap(Outcome.init)
        note = draft.note
        if draft.followUpOn >= today { followUpOn = draft.followUpOn }
        items = draft.items
        collected = draft.collected
        owedBefore = draft.owedBefore
        stockNote = draft.stockNote
        competitorNote = draft.competitorNote
        contact = draft.contact
        photos = draft.photos
    }

    /// Changes whenever something worth keeping does, without comparing photos.
    var draftVersion: Int {
        var hasher = Hasher()
        for text in [shopName, shopArea, note, collected, owedBefore, stockNote, competitorNote, contact.name, contact.phone] { hasher.combine(text) }
        hasher.combine(outcome)
        hasher.combine(followUpOn)
        for item in items { hasher.combine(item) }
        hasher.combine(photos.map(\.id))
        return hasher.finalize()
    }

    func keepDraft() {
        guard !isClosed, !isFixing, let drafts else { return }
        if hasInput { drafts.save(draft, shopID: draftShopID) } else { drafts.delete(shopID: draftShopID) }
    }

    /// Saved or discarded, so there is nothing to come back to.
    func close() {
        isClosed = true
        if !isFixing { drafts?.delete(shopID: draftShopID) }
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

    /// Shows the contact on record for the shop, unless one is being typed.
    private func showKnownContact() {
        guard contact == filledContact else { return }
        filledContact = knownShop?.contact ?? ShopContact()
        contact = filledContact
    }

    // MARK: Order and payment

    func addItem(_ item: OrderItem? = nil) {
        items.append(item.map { ItemDraft(name: $0.name, price: Money.typed($0.pricePaise)) } ?? ItemDraft())
    }

    func removeItem(_ id: ItemDraft.ID) { items.removeAll { $0.id == id } }

    /// Only an order has items. They are kept in the form in case the outcome is switched back.
    private var orderItems: [OrderItem] {
        outcome == .orderPlaced ? items.filter { !$0.isBlank }.compactMap(\.item) : []
    }
    var orderTotal: Int { orderItems.totalPaise }
    private var collectedPaise: Int? { collected.trimmed.isEmpty ? 0 : Money.paise(from: collected) }

    /// What the shop owed before this visit, as typed. nil if that isn't an amount.
    private var owedBeforePaise: Int? {
        owedBefore.trimmed.isEmpty ? recordedBalance : Money.paise(from: owedBefore)
    }
    private var recordedBalance: Int { knownShop?.balancePaise ?? 0 }
    private var adjustmentPaise: Int { features.showsBalance ? (owedBeforePaise ?? recordedBalance) - recordedBalance : 0 }
    /// What is on record, shown where a different amount can be typed.
    var recordedBalanceText: String {
        recordedBalance < 0 ? "-\(Money.typed(-recordedBalance))" : Money.typed(recordedBalance)
    }
    var adjustmentNotice: String? {
        adjustmentPaise == 0 ? nil : "The balance on record was \(BalanceText.make(recordedBalance)). This visit will correct it."
    }

    /// What the shop will owe once this visit is saved. nil if nothing is owed or changes.
    var balanceAfter: Int? {
        guard features.showsBalance else { return nil }
        let before = owedBeforePaise ?? recordedBalance
        let after = before + orderTotal - (collectedPaise ?? 0)
        return before == 0 && after == 0 ? nil : after
    }

    /// What has to be put right before saving, beyond text that is too long.
    var amountMessage: String? {
        if outcome == .orderPlaced {
            if items.contains(where: { !$0.isBlank && $0.item == nil }) { return "Give every item a name and a price, such as 120 or 99.50." }
            if items.count > VisitLimits.items { return "Keep an order to \(VisitLimits.items) items." }
        }
        if features.showsBalance && owedBeforePaise == nil { return "Enter what was owed as an amount, such as 500 or 99.50." }
        return collectedPaise == nil ? "Enter the payment as an amount, such as 500 or 99.50." : nil
    }

    // MARK: Photos

    var canAddPhoto: Bool { photos.count + photosLoading < VisitLimits.photos }

    /// `load` fetches the original. It is compressed before being kept.
    func addPhoto(_ kind: PhotoKind, load: @Sendable () async throws -> Data?) async {
        guard canAddPhoto else { return }
        photosLoading += 1
        defer { photosLoading -= 1 }
        if let original = try? await load(), let jpeg = await PhotoCompressor.jpeg(from: original) {
            photos.append(PhotoDraft(kind: kind, jpeg: jpeg))
        } else {
            photoFailed = true
        }
    }

    func removePhoto(_ id: PhotoDraft.ID) { photos.removeAll { $0.id == id } }

    var canSave: Bool {
        !shopName.trimmed.isEmpty && outcome != nil && tooLongMessage == nil && amountMessage == nil && photosLoading == 0
    }
    var hasInput: Bool {
        outcome != nil || !note.isEmpty || !items.isEmpty || !collected.isEmpty || !owedBefore.isEmpty || !stockNote.isEmpty
            || !competitorNote.isEmpty || !photos.isEmpty || photosLoading > 0 || contact != filledContact || (!isShopFixed && !(shopName.isEmpty && shopArea.isEmpty))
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
        let others = [("stock note", stockNote, VisitLimits.stockNote),
                      ("competitor note", competitorNote, VisitLimits.competitorNote),
                      ("contact name", contact.name, VisitLimits.contactName),
                      ("phone number", contact.phone, VisitLimits.contactPhone)]
            + (outcome == .orderPlaced ? items.map { ("item name", $0.name, VisitLimits.itemName) } : [])
        if let long = others.first(where: { $0.1.trimmed.unicodeScalars.count > $0.2 }) {
            return "Keep the \(long.0) under \(long.2) characters."
        }
        return nil
    }

    /// Returns true only once the visit is on disk, so the form knows it can close.
    func save() -> Bool {
        guard canSave, let outcome, let collectedPaise else { return false }
        let typedContact = ShopContact(name: contact.name.trimmed, phone: contact.phone.trimmed)
        do {
            // A known shop keeps its first spelling.
            let visit = Visit(
                shopName: knownShop?.name ?? shopName.trimmed,
                shopArea: knownShop?.area ?? shopArea.trimmed,
                outcome: outcome,
                note: note.trimmed,
                followUpOn: DayString.make(from: followUpOn),
                items: orderItems,
                collectedPaise: collectedPaise,
                adjustmentPaise: adjustmentPaise,
                stockNote: stockNote.trimmed,
                competitorNote: competitorNote.trimmed,
                contact: typedContact == (knownShop?.contact ?? ShopContact()) ? nil : typedContact,
                createdAt: refused?.createdAt ?? .now
            )
            try store.add(visit, photos: photos.map { VisitPhoto(kind: $0.kind, jpeg: $0.jpeg) }, replacing: refused)
        } catch {
            saveFailed = true
            return false
        }
        close()
        onSaved(outcome)
        return true
    }
}

/// One order line while it is being typed.
struct ItemDraft: Codable, Hashable, Identifiable {
    private(set) var id = UUID()
    var name = ""
    var quantity = 1
    var price = ""

    var isBlank: Bool { name.trimmed.isEmpty && price.trimmed.isEmpty }
    /// nil until it has a name and a valid price.
    var item: OrderItem? {
        guard !name.trimmed.isEmpty, let paise = Money.paise(from: price) else { return nil }
        return OrderItem(name: name.trimmed, quantity: quantity, pricePaise: paise)
    }
}

struct PhotoDraft: Codable, Identifiable {
    private(set) var id = UUID()
    let kind: PhotoKind
    let jpeg: Data
}

private extension VisitDraft {
    /// A refused visit, back in the form to be corrected.
    init(_ visit: Visit, followUpOn fallback: Date) {
        self.init(shopName: visit.shopName, shopArea: visit.shopArea, outcome: visit.outcome, note: visit.note,
                  followUpOn: visit.followUpDue ?? fallback,
                  items: visit.items.map { ItemDraft(name: $0.name, quantity: $0.quantity, price: Money.typed($0.pricePaise)) },
                  collected: visit.collectedPaise == 0 ? "" : Money.typed(visit.collectedPaise),
                  stockNote: visit.stockNote, competitorNote: visit.competitorNote,
                  contact: visit.contact ?? ShopContact(),
                  photos: visit.photos.compactMap { photo in
                      PhotoKind(rawValue: photo.kind).map { PhotoDraft(kind: $0, jpeg: photo.jpeg) }
                  })
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

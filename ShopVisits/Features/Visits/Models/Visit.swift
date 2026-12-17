import Foundation
import SwiftData

enum Outcome: String, CaseIterable, Identifiable {
    case orderPlaced = "Order placed"
    case noOrder = "No order"
    case followUp = "Follow up"
    case closed = "Shop closed"

    var id: Self { self }

    var systemImage: String {
        switch self {
        case .orderPlaced: "bag.fill"
        case .noOrder: "bag"
        case .followUp: "arrow.uturn.right"
        case .closed: "door.left.hand.closed"
        }
    }
}

/// The same limits as the database, so it never refuses a saved visit for length.
enum VisitLimits {
    static let shopName = 120
    static let shopArea = 120
    static let note = 2000
    static let stockNote = 500
    static let competitorNote = 500
    static let contactName = 120
    static let contactPhone = 40
    static let itemName = 120
    static let items = 50
    static let quantity = 9999
    static let photos = 6
}

@Model
final class Visit {
    /// Created on the phone and sent with every attempt, so the server can
    /// recognise a visit it already has.
    @Attribute(.unique) var id: UUID
    /// Who logged it. Set by VisitStore. The default covers visits saved before
    /// accounts existed.
    var ownerID: String = "demo"
    /// Empty for visits saved before shops had ids; use `shopID`.
    private var storedShopID: UUID?
    var shopName: String
    var shopArea: String = ""
    var outcome: String
    var note: String
    var createdAt: Date
    /// nil until the server has confirmed the visit.
    var syncedAt: Date?
    /// When the server says it received the visit. Only set by a download.
    var receivedAt: Date?
    /// A DayString, only for follow-ups.
    var followUpOn: String?
    var failedAttempts: Int
    /// The server refused what the visit says, so sending it unchanged won't help.
    var isRefused: Bool = false
    /// JSON, because it is only ever read and written whole. See `items`.
    private var itemsJSON: Data?
    var collectedPaise: Int = 0
    /// Added to the shop's balance: an earlier debt, or a correction.
    var adjustmentPaise: Int = 0
    var stockNote: String = ""
    var competitorNote: String = ""
    /// Only set when this visit added or changed the shop's contact.
    var contactName: String?
    var contactPhone: String?
    @Relationship(deleteRule: .cascade, inverse: \VisitPhoto.visit) var photos: [VisitPhoto] = []
    /// Counted here so that lists don't have to load the photos.
    var photoCount: Int = 0
    var photosToSend: Int = 0
    /// The server may have photos that this phone doesn't.
    var mayHavePhotosOnServer: Bool = false

    init(shopName: String, shopArea: String = "", outcome: Outcome, note: String,
         followUpOn: String? = nil, items: [OrderItem] = [], collectedPaise: Int = 0, adjustmentPaise: Int = 0,
         stockNote: String = "", competitorNote: String = "", contact: ShopContact? = nil,
         createdAt: Date = .now) {
        id = UUID()
        storedShopID = Shop.makeID(name: shopName, area: shopArea)
        self.shopName = shopName
        self.shopArea = shopArea
        self.followUpOn = outcome == .followUp ? followUpOn : nil
        self.outcome = outcome.rawValue
        self.note = note
        self.createdAt = createdAt
        failedAttempts = 0
        self.collectedPaise = collectedPaise
        self.adjustmentPaise = adjustmentPaise
        self.stockNote = stockNote
        self.competitorNote = competitorNote
        contactName = contact?.name
        contactPhone = contact?.phone
        self.items = outcome == .orderPlaced ? items : []
    }

    /// A visit downloaded from the server.
    init(_ received: ReceivedVisit) {
        let visit = received.visit
        id = visit.id
        ownerID = visit.ownerID
        storedShopID = visit.shopID
        shopName = visit.shopName
        shopArea = visit.shopArea
        outcome = visit.outcome
        note = visit.note
        createdAt = visit.createdAt
        followUpOn = visit.followUpOn
        syncedAt = .now
        receivedAt = received.receivedAt
        failedAttempts = 0
        collectedPaise = visit.collectedPaise
        adjustmentPaise = visit.adjustmentPaise
        mayHavePhotosOnServer = true
        stockNote = visit.stockNote
        competitorNote = visit.competitorNote
        contactName = visit.contactName
        contactPhone = visit.contactPhone
        items = visit.items
    }

    var items: [OrderItem] {
        get { itemsJSON.flatMap { try? JSONDecoder().decode([OrderItem].self, from: $0) } ?? [] }
        set { itemsJSON = newValue.isEmpty ? nil : try? JSONEncoder().encode(newValue) }
    }

    /// The contact this visit recorded, if it changed.
    var contact: ShopContact? {
        guard contactName != nil || contactPhone != nil else { return nil }
        return ShopContact(name: contactName ?? "", phone: contactPhone ?? "")
    }

    /// True once the server has the visit and all its photos.
    var isFullySynced: Bool { syncedAt != nil && photosToSend == 0 }

    var shopID: UUID { storedShopID ?? Shop.makeID(name: shopName, area: shopArea) }

    /// The start of the day to go back. The day after the visit if none was chosen.
    var followUpDue: Date? {
        guard outcome == Outcome.followUp.rawValue else { return nil }
        return followUpOn.flatMap(DayString.date)
            ?? Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: createdAt))
    }
}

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

    init(shopName: String, shopArea: String = "", outcome: Outcome, note: String,
         followUpOn: String? = nil, createdAt: Date = .now) {
        id = UUID()
        storedShopID = Shop.makeID(name: shopName, area: shopArea)
        self.shopName = shopName
        self.shopArea = shopArea
        self.followUpOn = outcome == .followUp ? followUpOn : nil
        self.outcome = outcome.rawValue
        self.note = note
        self.createdAt = createdAt
        failedAttempts = 0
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
    }

    var shopID: UUID { storedShopID ?? Shop.makeID(name: shopName, area: shopArea) }

    /// The start of the day to go back. The day after the visit if none was chosen.
    var followUpDue: Date? {
        guard outcome == Outcome.followUp.rawValue else { return nil }
        return followUpOn.flatMap(DayString.date)
            ?? Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: createdAt))
    }
}

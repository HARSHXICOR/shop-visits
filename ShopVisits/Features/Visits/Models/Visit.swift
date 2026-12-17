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
    var shopName: String
    var outcome: String
    var note: String
    var createdAt: Date
    /// nil until the server has confirmed the visit.
    var syncedAt: Date?
    var failedAttempts: Int

    init(shopName: String, outcome: Outcome, note: String, createdAt: Date = .now) {
        id = UUID()
        self.shopName = shopName
        self.outcome = outcome.rawValue
        self.note = note
        self.createdAt = createdAt
        failedAttempts = 0
    }
}

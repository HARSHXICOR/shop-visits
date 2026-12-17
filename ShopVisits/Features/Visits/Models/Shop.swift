import CryptoKit
import Foundation

/// A shop the agent has visited. Worked out from its visits, so it can never
/// disagree with them.
struct Shop: Identifiable, Equatable {
    let id: UUID
    let name: String
    let area: String
    let lastOutcome: String
    let lastVisit: Date
    let visitCount: Int
    /// Set while the latest visit asks for a follow-up. A newer visit clears it.
    let followUpDue: Date?
    /// The latest contact recorded on a visit.
    let contact: ShopContact
    /// Orders minus payments, plus any corrections, over every visit. Negative means paid in advance.
    let balancePaise: Int

    /// The same name and area always give the same id, whatever the capitals or
    /// spacing, so two phones that add a shop offline agree without a merge.
    /// The database migration and its test use this same rule.
    static func makeID(name: String, area: String) -> UUID {
        let key = normalized(name) + "\n" + normalized(area)
        let hash = Array(SHA256.hash(data: Data(key.utf8)).prefix(16))
        return hash.withUnsafeBytes { NSUUID(uuidBytes: $0.bindMemory(to: UInt8.self).baseAddress) as UUID }
    }

    private static func normalized(_ text: String) -> String {
        text.precomposedStringWithCanonicalMapping
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
            .lowercased()
    }

    /// `visits` must be all visits to one shop, newest first.
    init?(visits: [Visit]) {
        guard let latest = visits.first else { return nil }
        id = latest.shopID
        name = latest.shopName
        area = latest.shopArea
        lastOutcome = latest.outcome
        lastVisit = latest.createdAt
        visitCount = visits.count
        followUpDue = latest.followUpDue
        contact = visits.lazy.compactMap(\.contact).first ?? ShopContact()
        balancePaise = visits.reduce(0) { $0 + $1.items.totalPaise - $1.collectedPaise + $1.adjustmentPaise }
    }
}

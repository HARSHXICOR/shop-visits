import Foundation

struct VisitPayload: Codable, Sendable {
    let id: UUID
    let ownerID: String
    let shopName: String
    let outcome: String
    let note: String
    let createdAt: Date

    init(_ visit: Visit) {
        id = visit.id
        ownerID = visit.ownerID
        shopName = visit.shopName
        outcome = visit.outcome
        note = visit.note
        createdAt = visit.createdAt
    }
}

/// Returning means the server has the visit. Sending the same id twice must be safe.
protocol VisitAPI: Sendable {
    func send(_ visit: VisitPayload) async throws
}

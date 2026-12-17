import Foundation

/// One visit as it travels to and from the server.
struct VisitPayload: Sendable {
    let id: UUID
    let ownerID: String
    let shopID: UUID
    let shopName: String
    let shopArea: String
    let outcome: String
    let note: String
    let createdAt: Date
    let followUpOn: String?
}

extension VisitPayload {
    init(_ visit: Visit) {
        self.init(id: visit.id, ownerID: visit.ownerID, shopID: visit.shopID, shopName: visit.shopName,
                  shopArea: visit.shopArea, outcome: visit.outcome, note: visit.note,
                  createdAt: visit.createdAt, followUpOn: visit.followUpOn)
    }
}

struct ReceivedVisit: Sendable {
    let visit: VisitPayload
    /// The server's own clock, used to ask only for what is new next time.
    let receivedAt: Date
}

protocol VisitAPI: Sendable {
    /// Returning means the server has the visit. Sending the same id twice must be safe.
    func send(_ visit: VisitPayload) async throws
    /// The user's visits that reached the server since `date`, oldest first.
    /// An empty page means there are no more.
    func visits(receivedSince date: Date, skipping offset: Int) async throws -> [ReceivedVisit]
}

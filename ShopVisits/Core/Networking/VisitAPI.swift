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
    var items: [OrderItem] = []
    var collectedPaise = 0
    var stockNote = ""
    var competitorNote = ""
    var contactName: String?
    var contactPhone: String?
    var adjustmentPaise = 0
}

extension VisitPayload {
    init(_ visit: Visit) {
        self.init(id: visit.id, ownerID: visit.ownerID, shopID: visit.shopID, shopName: visit.shopName,
                  shopArea: visit.shopArea, outcome: visit.outcome, note: visit.note,
                  createdAt: visit.createdAt, followUpOn: visit.followUpOn,
                  items: visit.items, collectedPaise: visit.collectedPaise, stockNote: visit.stockNote,
                  competitorNote: visit.competitorNote, contactName: visit.contactName,
                  contactPhone: visit.contactPhone, adjustmentPaise: visit.adjustmentPaise)
    }
}

struct PhotoPayload: Sendable {
    let id: UUID
    let ownerID: String
    let visitID: UUID
    let kind: String
    let jpeg: Data
}

struct ReceivedVisit: Sendable {
    let visit: VisitPayload
    /// The server's own clock, used to ask only for what is new next time.
    let receivedAt: Date
}

/// The server understood the visit and won't accept it. Unlike a lost signal,
/// trying again unchanged doesn't help.
struct VisitRefused: Error {}

protocol VisitAPI: Sendable {
    /// Returning means the server has the visit. Sending the same id twice must be safe.
    /// Throws `VisitRefused` if the visit itself is the problem.
    func send(_ visit: VisitPayload) async throws
    /// Only called once the server has the photo's visit. Safe to repeat.
    func send(_ photo: PhotoPayload) async throws
    /// The photos the server has for a visit. Empty if none.
    func photos(ownerID: String, visitID: UUID) async throws -> [PhotoPayload]
    /// nil if the company hasn't set one for that month.
    func target(month: String) async throws -> MonthlyTarget?
    /// The user's visits that reached the server since `date`, oldest first.
    /// An empty page means there are no more.
    func visits(receivedSince date: Date, skipping offset: Int) async throws -> [ReceivedVisit]
}

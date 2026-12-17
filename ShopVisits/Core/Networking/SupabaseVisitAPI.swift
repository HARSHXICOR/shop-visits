import Foundation
import Supabase

struct SupabaseVisitAPI: VisitAPI {
    static let pageSize = 500
    let client: SupabaseClient

    func send(_ visit: VisitPayload) async throws {
        // The shop first, because a visit must point at one. Rows the server
        // already has are ignored, so retrying either step is safe.
        try await insert(ShopRecord(visit), into: "shops")
        try await insert(VisitRecord(visit), into: "visits")
    }

    func visits(receivedSince date: Date, skipping offset: Int) async throws -> [ReceivedVisit] {
        // Row level security limits this to the signed-in user.
        let rows: [VisitRecord] = try await client.from("visits")
            .select()
            .gte("received_at", value: date.formatted(.iso8601))
            .order("received_at").order("id")
            .range(from: offset, to: offset + Self.pageSize - 1)
            .execute().value
        return rows.compactMap(\.received)
    }

    private func insert(_ row: some Encodable & Sendable, into table: String) async throws {
        try await client.from(table)
            .upsert(row, onConflict: "user_id,id", returning: .minimal, ignoreDuplicates: true)
            .execute()
    }
}

// user_id is sent explicitly: if someone else has signed in meanwhile, RLS
// refuses the row instead of filing it under the wrong person.

private struct ShopRecord: Encodable {
    let user_id: String
    let id: UUID
    let name: String
    let area: String

    init(_ visit: VisitPayload) {
        user_id = visit.ownerID
        id = visit.shopID
        name = visit.shopName
        area = visit.shopArea
    }
}

private struct VisitRecord: Codable {
    let user_id: String
    let id: UUID
    let shop_id: UUID
    let shop_name: String
    let shop_area: String
    let outcome: String
    let note: String
    let created_at: Date
    let follow_up_on: String?
    var received_at: Date? // set by the server, so left out when sending

    init(_ visit: VisitPayload) {
        user_id = visit.ownerID
        id = visit.id
        shop_id = visit.shopID
        shop_name = visit.shopName
        shop_area = visit.shopArea
        outcome = visit.outcome
        note = visit.note
        created_at = visit.createdAt
        follow_up_on = visit.followUpOn
    }

    var received: ReceivedVisit? {
        guard let received_at else { return nil }
        return ReceivedVisit(
            visit: VisitPayload(id: id, ownerID: user_id.lowercased(), shopID: shop_id, shopName: shop_name,
                                shopArea: shop_area, outcome: outcome, note: note,
                                createdAt: created_at, followUpOn: follow_up_on),
            receivedAt: received_at
        )
    }
}

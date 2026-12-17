import Foundation
import Supabase

struct SupabaseVisitAPI: VisitAPI {
    static let pageSize = 500
    static let photoBucket = "visit-photos"
    let client: SupabaseClient

    func send(_ visit: VisitPayload) async throws {
        // The shop first, because a visit must point at one. Rows the server
        // already has are ignored, so retrying either step is safe.
        try await insert(ShopRecord(visit), into: "shops")
        try await insert(VisitRecord(visit), into: "visits")
    }

    func send(_ photo: PhotoPayload) async throws {
        // The folder is the user's id: the bucket's rules only allow that one.
        let name = "\(photo.kind.lowercased())-\(photo.id.uuidString.lowercased()).jpg"
        let path = "\(photo.ownerID)/\(photo.visitID.uuidString.lowercased())/\(name)"
        do {
            _ = try await client.storage.from(Self.photoBucket)
                .upload(path, data: photo.jpeg, options: FileOptions(contentType: "image/jpeg"))
        } catch let error as StorageError where error.statusCode == "409" || error.error == "Duplicate" {
            // An earlier attempt arrived and only its reply was lost.
        }
    }

    func photos(ownerID: String, visitID: UUID) async throws -> [PhotoPayload] {
        let bucket = client.storage.from(Self.photoBucket)
        let folder = "\(ownerID)/\(visitID.uuidString.lowercased())"
        var photos: [PhotoPayload] = []
        for file in try await bucket.list(path: folder) {
            // Named "<kind>-<photo id>.jpg" by send(_:).
            let parts = file.name.replacing(".jpg", with: "").split(separator: "-", maxSplits: 1)
            guard parts.count == 2, let id = UUID(uuidString: String(parts[1])) else { continue }
            photos.append(PhotoPayload(id: id, ownerID: ownerID, visitID: visitID, kind: parts[0].capitalized,
                                       jpeg: try await bucket.download(path: "\(folder)/\(file.name)")))
        }
        return photos
    }

    func target(month: String) async throws -> MonthlyTarget? {
        let rows: [TargetRecord] = try await client.from("targets")
            .select("month,visits,sales_paise")
            .eq("month", value: month)
            .limit(1)
            .execute().value
        return rows.first.map { MonthlyTarget(month: $0.month, visits: $0.visits, salesPaise: $0.sales_paise) }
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
        do {
            try await client.from(table)
                .upsert(row, onConflict: "user_id,id", returning: .minimal, ignoreDuplicates: true)
                .execute()
        } catch let error as PostgrestError where error.code?.hasPrefix("22") == true || error.code?.hasPrefix("23") == true {
            // Postgres's codes for bad data and broken rules. Anything else, such
            // as an expired session, can pass on a later try.
            throw VisitRefused()
        }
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

private struct TargetRecord: Decodable {
    let month: String
    let visits: Int
    let sales_paise: Int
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
    let items: [OrderItem]
    let collected_paise: Int
    let stock_note: String
    let competitor_note: String
    let contact_name: String?
    let contact_phone: String?
    let adjustment_paise: Int? // left out when zero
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
        items = visit.items
        collected_paise = visit.collectedPaise
        stock_note = visit.stockNote
        competitor_note = visit.competitorNote
        contact_name = visit.contactName
        contact_phone = visit.contactPhone
        adjustment_paise = visit.adjustmentPaise == 0 ? nil : visit.adjustmentPaise
    }

    var received: ReceivedVisit? {
        guard let received_at else { return nil }
        return ReceivedVisit(
            visit: VisitPayload(id: id, ownerID: user_id.lowercased(), shopID: shop_id, shopName: shop_name,
                                shopArea: shop_area, outcome: outcome, note: note,
                                createdAt: created_at, followUpOn: follow_up_on,
                                items: items, collectedPaise: collected_paise, stockNote: stock_note,
                                competitorNote: competitor_note, contactName: contact_name,
                                contactPhone: contact_phone, adjustmentPaise: adjustment_paise ?? 0),
            receivedAt: received_at
        )
    }
}

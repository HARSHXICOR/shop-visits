import Foundation
import Supabase

struct SupabaseVisitAPI: VisitAPI {
    let client: SupabaseClient

    func send(_ visit: VisitPayload) async throws {
        // A visit the server already has is ignored, so retries are safe.
        try await client.from("visits")
            .upsert(Row(visit), onConflict: "user_id,id", returning: .minimal, ignoreDuplicates: true)
            .execute()
    }

    private struct Row: Encodable {
        let user_id: String
        let id: UUID
        let shop_name: String
        let outcome: String
        let note: String
        let created_at: Date

        init(_ visit: VisitPayload) {
            // Sent explicitly: if someone else has signed in meanwhile, RLS
            // refuses the visit instead of filing it under the wrong person.
            user_id = visit.ownerID
            id = visit.id
            shop_name = visit.shopName
            outcome = visit.outcome
            note = visit.note
            created_at = visit.createdAt
        }
    }
}

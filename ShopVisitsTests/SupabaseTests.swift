import Foundation
import os
import Testing
@testable import ShopVisits

/// Checks what the app sends to Supabase, without a Supabase project.
@Suite(.serialized)
@MainActor
struct SupabaseTests {
    private func api() throws -> SupabaseVisitAPI {
        let config = try #require(SupabaseConfig(host: "example.test", publishableKey: "publishable"))
        let sessionConfig = URLSessionConfiguration.ephemeral
        sessionConfig.protocolClasses = [FakeServer.self]
        return SupabaseVisitAPI(client: config.makeClient(session: URLSession(configuration: sessionConfig)) { "user-token" })
    }

    private var payload: VisitPayload {
        let visit = Visit(shopName: "Corner Shop", outcome: .noOrder, note: "Hi")
        visit.ownerID = "ana"
        return VisitPayload(visit)
    }

    @Test func sendsTheShopThenTheVisitAsRetrySafeInserts() async throws {
        FakeServer.reply(201)
        try await api().send(payload)

        let requests = FakeServer.requests
        #expect(requests.map { $0.0.url?.path() } == ["/rest/v1/shops", "/rest/v1/visits"])
        for (request, _) in requests {
            #expect(request.httpMethod == "POST")
            #expect(request.url?.query()?.removingPercentEncoding?.contains("on_conflict=user_id,id") == true)
            #expect(request.value(forHTTPHeaderField: "Prefer")?.contains("resolution=ignore-duplicates") == true)
            #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer user-token")
        }

        let shop = try #require(try JSONSerialization.jsonObject(with: requests[0].1) as? [String: Any])
        let visit = try #require(try JSONSerialization.jsonObject(with: requests[1].1) as? [String: Any])
        #expect(Set(shop.keys) == ["user_id", "id", "name", "area"])
        #expect(Set(visit.keys).subtracting(["follow_up_on", "contact_name", "contact_phone"]) == ["user_id", "id", "shop_id", "shop_name", "shop_area", "outcome", "note", "created_at",
                                                                  "items", "collected_paise", "stock_note", "competitor_note"])
        #expect(visit["shop_id"] as? String == shop["id"] as? String)
        #expect(visit["user_id"] as? String == "ana")
    }

    @Test func readsVisitsInTheFormatPostgresReturns() async throws {
        FakeServer.reply(200, """
        [{"user_id":"ana","id":"11111111-0000-0000-0000-000000000000","shop_id":"22222222-0000-0000-0000-000000000000",
          "shop_name":"Corner Shop","shop_area":"","outcome":"Follow up","note":"","follow_up_on":"2026-12-20",
          "items":[{"name":"Tea","quantity":2,"price_paise":12050}],"collected_paise":5000,"stock_note":"","competitor_note":"",
          "contact_name":"Asha","contact_phone":null,
          "created_at":"2026-12-17T07:02:00+00:00","received_at":"2026-12-17T07:02:33.229695+00:00"}]
        """)
        let visits = try await api().visits(receivedSince: .distantPast, skipping: 0)
        #expect(visits.first?.visit.followUpOn == "2026-12-20")
        #expect(visits.first?.visit.items == [OrderItem(name: "Tea", quantity: 2, pricePaise: 120_50)])
        #expect(visits.first.map { Visit($0).contact } == ShopContact(name: "Asha"))
        let seconds = try #require(visits.first).receivedAt.timeIntervalSince(try #require(visits.first).visit.createdAt)
        #expect(abs(seconds - 33.23) < 0.01)
        #expect(FakeServer.requests.first?.0.url?.query()?.contains("received_at=gte.") == true)
    }

    @Test func aPhotoGoesInTheUsersOwnFolder() async throws {
        FakeServer.reply(200, #"{"Key":"k","Id":"11111111-0000-0000-0000-000000000000"}"#)
        let photo = PhotoPayload(id: UUID(), ownerID: "ana", visitID: UUID(), kind: "Bill", jpeg: Data("jpeg".utf8))
        try await api().send(photo)
        let request = try #require(FakeServer.requests.first?.0)
        #expect(request.url?.path() == "/storage/v1/object/visit-photos/ana/\(photo.visitID.uuidString.lowercased())/bill-\(photo.id.uuidString.lowercased()).jpg")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer user-token")

        // Sent again after a lost reply: the server already has it.
        FakeServer.reply(400, #"{"statusCode":"409","error":"Duplicate","message":"The resource already exists"}"#)
        try await api().send(photo)
        FakeServer.reply(400, #"{"statusCode":"403","error":"Unauthorized","message":"refused"}"#)
        await #expect(throws: (any Error).self) { try await api().send(photo) }
    }

    @Test func readsTheMonthsTarget() async throws {
        FakeServer.reply(200, #"[{"month":"2026-12-01","visits":80,"sales_paise":5000000}]"#)
        #expect(try await api().target(month: "2026-12-01") == MonthlyTarget(month: "2026-12-01", visits: 80, salesPaise: 50_000_00))
        FakeServer.reply(200, "[]")
        #expect(try await api().target(month: "2026-12-01") == nil)
    }

    @Test func aRefusedVisitIsAnError() async throws {
        FakeServer.reply(403)
        await #expect(throws: (any Error).self) { try await api().send(payload) }
    }

    @Test func onlyAProblemWithTheVisitItselfCountsAsRefused() async throws {
        FakeServer.reply(400, #"{"code":"23514","message":"check"}"#)
        await #expect(throws: VisitRefused.self) { try await api().send(payload) }
        for code in ["42501", "PGRST204", "PGRST301"] { // no access, an older database, an expired session
            FakeServer.reply(400, #"{"code":"\#(code)","message":"later"}"#)
            do {
                try await api().send(payload)
                Issue.record("\(code) was accepted")
            } catch { #expect(!(error is VisitRefused), "\(code)") }
        }
    }

    @Test func aCorrectionIsOnlySentWhenThereIsOne() async throws {
        FakeServer.reply(201)
        var corrected = payload
        corrected.adjustmentPaise = -500
        try await api().send(corrected)
        let visit = try #require(try JSONSerialization.jsonObject(with: FakeServer.requests[1].1) as? [String: Any])
        #expect(visit["adjustment_paise"] as? Int == -500)
    }

    @Test func missingSettingsMeanDemoMode() {
        #expect(SupabaseConfig(host: "", publishableKey: "") == nil)
        #expect(SupabaseConfig(host: "abc.supabase.co", publishableKey: "") == nil)
    }
}

private final class FakeServer: URLProtocol {
    private static let state = OSAllocatedUnfairLock<(status: Int, reply: String, requests: [(URLRequest, Data)])>(initialState: (201, "", []))
    static var requests: [(URLRequest, Data)] { state.withLock { $0.requests } }
    static func reply(_ status: Int, _ body: String = "{\"message\":\"test\"}") { state.withLock { $0 = (status, body, []) } }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        var body = request.httpBody ?? Data()
        if let stream = request.httpBodyStream {
            stream.open()
            var buffer = [UInt8](repeating: 0, count: 4096)
            while case let count = stream.read(&buffer, maxLength: buffer.count), count > 0 {
                body.append(contentsOf: buffer[..<count])
            }
            stream.close()
        }
        let received = (request, body)
        let (status, reply) = Self.state.withLock { $0.requests.append(received); return ($0.status, $0.reply) }
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(reply.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

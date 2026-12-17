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

    @Test func sendsARetrySafeInsertAsTheSignedInUser() async throws {
        FakeServer.reply(201)
        try await api().send(payload)

        let (request, body) = try #require(FakeServer.last)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.path() == "/rest/v1/visits")
        #expect(request.url?.query()?.removingPercentEncoding?.contains("on_conflict=user_id,id") == true)
        #expect(request.value(forHTTPHeaderField: "Prefer")?.contains("resolution=ignore-duplicates") == true)
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer user-token")

        let row = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(Set(row.keys) == ["user_id", "id", "shop_name", "outcome", "note", "created_at"])
        #expect(row["user_id"] as? String == "ana")
    }

    @Test func aRefusedVisitIsAnError() async throws {
        FakeServer.reply(403)
        await #expect(throws: (any Error).self) { try await api().send(payload) }
    }

    @Test func missingSettingsMeanDemoMode() {
        #expect(SupabaseConfig(host: "", publishableKey: "") == nil)
        #expect(SupabaseConfig(host: "abc.supabase.co", publishableKey: "") == nil)
    }
}

private final class FakeServer: URLProtocol {
    private static let state = OSAllocatedUnfairLock<(status: Int, last: (URLRequest, Data)?)>(initialState: (201, nil))
    static var last: (URLRequest, Data)? { state.withLock { $0.last } }
    static func reply(_ status: Int) { state.withLock { $0 = (status, nil) } }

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
        let status = Self.state.withLock { $0.last = received; return $0.status }
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data("{\"message\":\"test\"}".utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

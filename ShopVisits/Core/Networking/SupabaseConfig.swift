import Foundation
import Supabase

/// From Config/Supabase.xcconfig, by way of Info.plist. nil means demo mode.
struct SupabaseConfig {
    static let redirectURL = URL(string: "com.example.shopvisits://auth-callback")!

    let url: URL
    let publishableKey: String

    init?(host: String?, publishableKey: String?) {
        guard let host, !host.isEmpty, let publishableKey, !publishableKey.isEmpty,
              let url = URL(string: "https://\(host)") else { return nil }
        self.url = url
        self.publishableKey = publishableKey
    }

    static var fromBundle: SupabaseConfig? {
        // UI tests launch with "-forceDemo YES", so they never use a live project.
        guard !UserDefaults.standard.bool(forKey: "forceDemo") else { return nil }
        return SupabaseConfig(
            host: Bundle.main.object(forInfoDictionaryKey: "SupabaseHost") as? String,
            publishableKey: Bundle.main.object(forInfoDictionaryKey: "SupabasePublishableKey") as? String
        )
    }

    /// `session` and `accessToken` are only for tests.
    func makeClient(session: URLSession = .shared,
                    accessToken: (@Sendable () async throws -> String?)? = nil) -> SupabaseClient {
        SupabaseClient(
            supabaseURL: url,
            supabaseKey: publishableKey,
            options: .init(
                auth: .init(
                    redirectToURL: Self.redirectURL,
                    // Opens the app with the saved session even if it has expired
                    // and there is no signal to refresh it.
                    emitLocalSessionAsInitialSession: true,
                    accessToken: accessToken
                ),
                global: .init(session: session)
            )
        )
    }
}

import Foundation
import Supabase

/// Google sign-in through Supabase. The SDK keeps the session in the Keychain
/// and refreshes it.
@MainActor
struct SupabaseAuthService: AuthService {
    let client: SupabaseClient
    let isDemo = false

    func users() -> AsyncStream<AppUser?> {
        let changes = client.auth.authStateChanges
        return AsyncStream { continuation in
            let task = Task {
                for await (_, session) in changes {
                    continuation.yield(session.map { AppUser($0.user) })
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func signIn() async throws {
        try await client.auth.signInWithOAuth(provider: .google)
    }

    func deleteAccount() async throws {
        // The server works out whose account it is from the session's token.
        try await client.functions.invoke("delete-account")
    }

    func signOut() async {
        // Clears the session on this phone first, so it works without signal too.
        try? await client.auth.signOut(scope: .local)
    }
}

private extension AppUser {
    init(_ user: User) {
        self.init(
            id: user.id.uuidString.lowercased(),
            name: user.userMetadata["full_name"]?.stringValue ?? user.email ?? "Signed in",
            email: user.email
        )
    }
}

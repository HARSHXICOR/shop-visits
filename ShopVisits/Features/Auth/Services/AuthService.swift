import Foundation

@MainActor
protocol AuthService {
    /// True when there is no backend and the app runs against the fake server.
    var isDemo: Bool { get }
    /// The signed-in user now, then every change. nil means signed out.
    func users() -> AsyncStream<AppUser?>
    func signIn() async throws
    func signOut() async
    /// Deletes the user and everything the server has of theirs. Needs signal.
    func deleteAccount() async throws
}

/// Lets the app run without a Supabase project.
@MainActor
final class DemoAuthService: AuthService {
    static let userID = "demo"
    private static let key = "demoSignedIn"
    private let user = AppUser(id: userID, name: "Demo agent", email: nil)
    private let changes = AsyncStream.makeStream(of: AppUser?.self)

    let isDemo = true

    func users() -> AsyncStream<AppUser?> {
        changes.continuation.yield(UserDefaults.standard.bool(forKey: Self.key) ? user : nil)
        return changes.stream
    }

    func signIn() async throws {
        UserDefaults.standard.set(true, forKey: Self.key)
        changes.continuation.yield(user)
    }

    /// There is no server, so there is only the phone to clear.
    func deleteAccount() async throws {}

    func signOut() async {
        UserDefaults.standard.set(false, forKey: Self.key)
        changes.continuation.yield(nil)
    }
}

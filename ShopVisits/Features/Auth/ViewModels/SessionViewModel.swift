import AuthenticationServices
import Observation

/// Decides between the sign-in screen and the visits of whoever is signed in.
@MainActor
@Observable
final class SessionViewModel {
    enum State {
        case loading
        case signedOut
        case signedIn(TodayViewModel)
    }

    private(set) var state = State.loading
    private(set) var isSigningIn = false
    var signInFailed = false

    private let auth: any AuthService
    private let makeToday: (AppUser) -> TodayViewModel
    private var userID: String?
    private var watching: Task<Void, Never>?

    var isDemo: Bool { auth.isDemo }

    init(auth: any AuthService, makeToday: @escaping (AppUser) -> TodayViewModel) {
        self.auth = auth
        self.makeToday = makeToday
    }

    /// Safe to call again. The screen calls it, and so does a background wake-up,
    /// which may have no screen.
    func start() {
        if watching == nil { watching = Task { await watchUser() } }
    }

    func syncInBackground() async {
        start()
        // The saved session is read from the phone, so this is quick.
        for _ in 0..<100 {
            guard case .loading = state else { break }
            try? await Task.sleep(for: .milliseconds(50))
        }
        guard case .signedIn(let today) = state else { return }
        await today.syncOnce()
        today.reload()
        if today.hasMoreToSend { BackgroundSync.schedule() }
    }

    func watchUser() async {
        for await user in auth.users() { show(user) }
    }

    func signIn() async {
        isSigningIn = true
        defer { isSigningIn = false }
        do {
            try await auth.signIn()
        } catch ASWebAuthenticationSessionError.canceledLogin {
            // Closing the Google page is a choice, not an error.
        } catch {
            signInFailed = true
        }
    }

    func signOut() async {
        await auth.signOut()
    }

    /// Returns false, with nothing deleted from this phone, if the server
    /// didn't confirm it.
    func deleteAccount() async -> Bool {
        guard case .signedIn(let today) = state else { return false }
        await today.pauseSync() // a photo sent meanwhile would outlive the account
        do {
            try await auth.deleteAccount()
        } catch {
            today.resumeSync()
            return false
        }
        show(nil) // before erasing, so no screen still shows what is erased
        today.eraseFromPhone()
        await auth.signOut()
        return true
    }

    private func show(_ user: AppUser?) {
        guard let user else {
            stopCurrent()
            userID = nil
            state = .signedOut
            return
        }
        // Token refreshes also arrive here; only a different user matters.
        guard user.id != userID else { return }
        stopCurrent()
        userID = user.id
        state = .signedIn(makeToday(user))
    }

    private func stopCurrent() {
        if case .signedIn(let today) = state { today.stop() }
    }
}

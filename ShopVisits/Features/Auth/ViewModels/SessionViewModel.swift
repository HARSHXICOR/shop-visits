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

    var isDemo: Bool { auth.isDemo }

    init(auth: any AuthService, makeToday: @escaping (AppUser) -> TodayViewModel) {
        self.auth = auth
        self.makeToday = makeToday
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

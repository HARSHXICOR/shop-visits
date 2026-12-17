import SwiftUI

struct RootView: View {
    let session: SessionViewModel

    var body: some View {
        Group {
            switch session.state {
            case .loading:
                Color(.systemGroupedBackground).ignoresSafeArea()
            case .signedOut:
                SignInView(session: session)
            case .signedIn(let today):
                TodayView(viewModel: today) { Task { await session.signOut() } }
                    .id(ObjectIdentifier(today))
            }
        }
        .task { await session.watchUser() }
    }
}

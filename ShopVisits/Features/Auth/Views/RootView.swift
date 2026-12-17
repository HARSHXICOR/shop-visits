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
                Group {
                    if today.features.isSetUp {
                        TodayView(viewModel: today, onSignOut: { Task { await session.signOut() } },
                                  onDeleteAccount: { await session.deleteAccount() })
                    } else {
                        FirstRunView(viewModel: today)
                    }
                }
                .id(ObjectIdentifier(today))
            }
        }
        .task { await session.watchUser() }
    }
}

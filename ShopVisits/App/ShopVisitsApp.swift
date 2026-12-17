import SwiftUI

@main
struct ShopVisitsApp: App {
    private let setup = Result { try AppServices() }

    var body: some Scene {
        WindowGroup {
            switch setup {
            case .success(let services):
                RootView(session: services.session)
            case .failure(let error):
                // Never delete the database to recover: it may hold unsynced visits.
                ContentUnavailableView(
                    "Can't open your visits",
                    systemImage: "exclamationmark.triangle",
                    description: Text("Don't delete the app, as your visits may still be on this phone. \(error.localizedDescription)")
                )
            }
        }
        .backgroundTask(.appRefresh(BackgroundSync.identifier)) {
            if case .success(let services) = await setup { await services.session.syncInBackground() }
        }
    }
}

import SwiftData

/// Builds the app's objects once and connects them.
@MainActor
struct AppServices {
    let session: SessionViewModel

    init() throws {
        let container = try ModelContainer(for: Visit.self)
        let reminders = NotificationReminders()
        let auth: any AuthService
        let api: any VisitAPI

        if let client = SupabaseConfig.fromBundle?.makeClient() {
            auth = SupabaseAuthService(client: client)
            api = SupabaseVisitAPI(client: client)
        } else {
            auth = DemoAuthService()
            api = StubVisitAPI()
        }

        session = SessionViewModel(auth: auth) { user in
            let store = VisitStore(container: container, ownerID: user.id)
            return TodayViewModel(user: user, isDemo: auth.isDemo, store: store,
                                  engine: SyncEngine(store: store, api: api), reminders: reminders)
        }
    }
}

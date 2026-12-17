import BackgroundTasks

/// Asks iOS to wake the app to send what is left. iOS decides when, from how
/// often the app is used, the battery and the network.
enum BackgroundSync {
    /// Also listed in Info.plist, or iOS refuses it.
    static let identifier = "com.example.ShopVisits.sync"

    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = .now.addingTimeInterval(15 * 60)
        // Fails in the simulator and when the user has switched it off. The
        // visits then go out when the app is next opened.
        try? BGTaskScheduler.shared.submit(request)
    }
}

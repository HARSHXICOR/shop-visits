import Foundation

/// What the stub pretends the network is doing. Chosen from the account menu.
enum SignalMode: String, CaseIterable, Identifiable {
    case online = "Online"
    case offline = "No signal"
    case flaky = "Patchy signal"

    static let key = "signalMode"
    var id: Self { self }

    static var current: SignalMode {
        UserDefaults.standard.string(forKey: key).flatMap(SignalMode.init) ?? .online
    }
}

/// Stands in for the real server in demo mode and in tests.
actor StubVisitAPI: VisitAPI {
    private let mode: @Sendable () -> SignalMode
    private let latency: Duration
    private var requests = 0
    private(set) var received: [UUID: VisitPayload] = [:]

    init(latency: Duration = .milliseconds(700),
         mode: @escaping @Sendable () -> SignalMode = { .current }) {
        self.latency = latency
        self.mode = mode
    }

    func send(_ visit: VisitPayload) async throws {
        try await Task.sleep(for: latency)
        switch mode() {
        case .online:
            received[visit.id] = visit
        case .offline:
            throw URLError(.notConnectedToInternet)
        case .flaky:
            // The nasty case: the server stores the visit but every other reply
            // is lost, so the phone has to send it again.
            received[visit.id] = visit
            requests += 1
            if requests % 2 == 1 { throw URLError(.networkConnectionLost) }
        }
    }

    /// The fake server forgets everything when the app quits, so it has
    /// nothing to give back.
    func visits(receivedSince date: Date, skipping offset: Int) async throws -> [ReceivedVisit] {
        if mode() == .offline { throw URLError(.notConnectedToInternet) }
        return []
    }
}

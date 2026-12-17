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
    private(set) var photos: [UUID: PhotoPayload] = [:]

    init(latency: Duration = .milliseconds(700),
         mode: @escaping @Sendable () -> SignalMode = { .current }) {
        self.latency = latency
        self.mode = mode
    }

    func send(_ visit: VisitPayload) async throws {
        try await answer { received[visit.id] = visit }
    }

    func send(_ photo: PhotoPayload) async throws {
        try await answer { photos[photo.id] = photo }
    }

    func photos(ownerID: String, visitID: UUID) async throws -> [PhotoPayload] {
        if mode() == .offline { throw URLError(.notConnectedToInternet) }
        return photos.values.filter { $0.visitID == visitID && $0.ownerID == ownerID }
    }

    /// An example, so the demo has something to show.
    func target(month: String) async throws -> MonthlyTarget? {
        if mode() == .offline { throw URLError(.notConnectedToInternet) }
        return MonthlyTarget(month: month, visits: 100, salesPaise: 50_000_00)
    }

    private func answer(storing store: () -> Void) async throws {
        try await Task.sleep(for: latency)
        switch mode() {
        case .online:
            store()
        case .offline:
            throw URLError(.notConnectedToInternet)
        case .flaky:
            // The nasty case: the server stores what was sent but every other reply
            // is lost, so the phone has to send it again.
            store()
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

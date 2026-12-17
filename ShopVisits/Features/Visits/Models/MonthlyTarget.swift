import Foundation

/// What an employee is asked to reach in a month. Set by the company on the
/// server; the app can only read it.
struct MonthlyTarget: Codable, Equatable, Sendable {
    /// The first day of the month, as a DayString.
    let month: String
    let visits: Int
    let salesPaise: Int
}

/// What the employee has done so far this month, worked out from the visits.
struct MonthProgress: Equatable {
    var visits = 0
    var salesPaise = 0
    var collectedPaise = 0

    init(visits: [Visit] = [], since start: Date) {
        for visit in visits where visit.createdAt >= start {
            self.visits += 1
            salesPaise += visit.items.totalPaise
            collectedPaise += visit.collectedPaise
        }
    }
}

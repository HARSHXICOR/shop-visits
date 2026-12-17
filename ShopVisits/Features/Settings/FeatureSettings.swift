import Foundation
import Observation

/// Parts of the app an employee can switch off. Logging a visit, follow-ups and
/// sync are always on.
enum Feature: String, CaseIterable, Identifiable {
    case orders, payments, photos, contacts, reminders, target, notes

    var id: Self { self }
    /// Off until asked for, to keep the form short.
    var isOnByDefault: Bool { self != .notes }

    var title: String {
        switch self {
        case .orders: "Order items"
        case .payments: "Payments"
        case .photos: "Photos"
        case .contacts: "Shop contacts"
        case .reminders: "Follow-up reminders"
        case .target: "Monthly progress"
        case .notes: "Stock and competitor notes"
        }
    }

    var systemImage: String {
        switch self {
        case .orders: "list.bullet.clipboard"
        case .payments: "indianrupeesign.circle"
        case .photos: "camera"
        case .contacts: "phone"
        case .reminders: "bell"
        case .target: "chart.bar"
        case .notes: "note.text"
        }
    }

    var detail: String {
        switch self {
        case .orders: "List what was ordered, with prices"
        case .payments: "Record money collected, and what a shop owes"
        case .photos: "Shelf, shopfront or bill"
        case .contacts: "Owner's name, with call and WhatsApp"
        case .reminders: "A notification at 9 am on the day"
        case .target: "Visits and sales this month"
        case .notes: "Two extra notes on each visit"
        }
    }
}

/// One user's choices, kept on this phone.
@MainActor
@Observable
final class FeatureSettings {
    private(set) var enabled: Set<Feature>
    /// False until the first-run screen has been closed.
    private(set) var isSetUp: Bool

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let userID: String
    private var choicesKey: String { "features-\(userID)" }
    private var setUpKey: String { "setUp-\(userID)" }

    init(userID: String, defaults: UserDefaults = .standard) {
        self.userID = userID
        self.defaults = defaults
        // Only what was chosen is stored, so a feature added later starts at its default.
        let choices = defaults.dictionary(forKey: "features-\(userID)") as? [String: Bool] ?? [:]
        enabled = Set(Feature.allCases.filter { choices[$0.rawValue] ?? $0.isOnByDefault })
        isSetUp = defaults.bool(forKey: "setUp-\(userID)")
    }

    func set(_ feature: Feature, on isOn: Bool) {
        if isOn { enabled.insert(feature) } else { enabled.remove(feature) }
        var choices = defaults.dictionary(forKey: choicesKey) ?? [:]
        choices[feature.rawValue] = isOn
        defaults.set(choices, forKey: choicesKey)
    }

    func forget() {
        defaults.removeObject(forKey: choicesKey)
        defaults.removeObject(forKey: setUpKey)
    }

    func finishSetUp() {
        isSetUp = true
        defaults.set(true, forKey: setUpKey)
    }
}

extension Set<Feature> {
    /// A balance needs both sides, or it would be wrong.
    var showsBalance: Bool { contains(.orders) && contains(.payments) }
}

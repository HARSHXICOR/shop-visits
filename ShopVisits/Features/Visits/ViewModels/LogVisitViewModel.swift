import Foundation
import Observation

@MainActor
@Observable
final class LogVisitViewModel {
    var shopName = ""
    var outcome: Outcome?
    var note = ""
    var saveFailed = false

    private let store: VisitStore
    private let onSaved: () -> Void

    init(store: VisitStore, onSaved: @escaping () -> Void) {
        self.store = store
        self.onSaved = onSaved
    }

    var canSave: Bool { !shopName.trimmed.isEmpty && outcome != nil && tooLongMessage == nil }

    var tooLongMessage: String? {
        // Counted the way Postgres counts, where one emoji can be several characters.
        if shopName.trimmed.unicodeScalars.count > VisitLimits.shopName {
            return "Keep the shop name under \(VisitLimits.shopName) characters."
        }
        if note.trimmed.unicodeScalars.count > VisitLimits.note {
            return "Keep the note under \(VisitLimits.note) characters."
        }
        return nil
    }
    var hasInput: Bool { !shopName.isEmpty || outcome != nil || !note.isEmpty }

    /// Returns true only once the visit is on disk, so the form knows it can close.
    func save() -> Bool {
        guard canSave, let outcome else { return false }
        do {
            try store.add(Visit(shopName: shopName.trimmed, outcome: outcome, note: note.trimmed))
        } catch {
            saveFailed = true
            return false
        }
        onSaved()
        return true
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

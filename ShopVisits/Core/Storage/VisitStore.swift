import Foundation
import SwiftData

/// One user's visits. Every write goes through here and is saved at once.
@MainActor
struct VisitStore {
    /// Held because a context crashes if it outlives its container.
    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }
    private let ownerID: String

    init(container: ModelContainer, ownerID: String) {
        self.container = container
        self.ownerID = ownerID
    }

    /// Throws if the visit did not reach disk, so the form can stay open.
    func add(_ visit: Visit) throws {
        visit.ownerID = ownerID
        context.insert(visit)
        try save()
    }

    /// Newest first: visits since `day`, plus older ones that still haven't synced.
    func visits(since day: Date) throws -> [Visit] {
        let ownerID = ownerID
        return try context.fetch(FetchDescriptor<Visit>(
            predicate: #Predicate { $0.ownerID == ownerID && ($0.createdAt >= day || $0.syncedAt == nil) },
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        ))
    }

    /// Oldest first, from any day.
    func unsynced() throws -> [Visit] {
        let ownerID = ownerID
        return try context.fetch(FetchDescriptor<Visit>(
            predicate: #Predicate { $0.ownerID == ownerID && $0.syncedAt == nil },
            sortBy: [SortDescriptor(\.createdAt)]
        ))
    }

    func markSynced(_ visit: Visit) throws {
        visit.syncedAt = .now
        try save()
    }

    func markFailed(_ visit: Visit) throws {
        visit.failedAttempts += 1
        try save()
    }

    private func save() throws {
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}

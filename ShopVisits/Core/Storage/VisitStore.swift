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
    /// The photos are saved in the same step, so neither exists without the other.
    /// `refused` is the visit this one corrects. The server never took it.
    func add(_ visit: Visit, photos: [VisitPhoto] = [], replacing refused: Visit? = nil) throws {
        if let refused { context.delete(refused) }
        visit.ownerID = ownerID
        context.insert(visit)
        for photo in photos {
            photo.ownerID = ownerID
            context.insert(photo)
            photo.visit = visit
        }
        visit.photoCount = photos.count
        visit.photosToSend = photos.count
        try save()
    }

    /// Newest first.
    func all() throws -> [Visit] {
        let ownerID = ownerID
        return try context.fetch(FetchDescriptor<Visit>(
            predicate: #Predicate { $0.ownerID == ownerID },
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        ))
    }

    /// Oldest first, from any day.
    func unsynced(includingRefused: Bool = true) throws -> [Visit] {
        let ownerID = ownerID
        return try context.fetch(FetchDescriptor<Visit>(
            predicate: #Predicate { $0.ownerID == ownerID && $0.syncedAt == nil },
            sortBy: [SortDescriptor(\.createdAt)]
        )).filter { includingRefused || !$0.isRefused }
    }

    func markSynced(_ visit: Visit) throws {
        visit.syncedAt = .now
        visit.isRefused = false
        try save()
    }

    /// Photos whose visit the server already has.
    func unsyncedPhotos() throws -> [VisitPhoto] {
        let ownerID = ownerID
        return try context.fetch(FetchDescriptor<VisitPhoto>(
            predicate: #Predicate { $0.ownerID == ownerID && $0.syncedAt == nil }
        )).filter { $0.visit?.syncedAt != nil }
    }

    func markSynced(_ photo: VisitPhoto) throws {
        photo.syncedAt = .now
        photo.visit?.photosToSend -= 1
        try save()
    }

    func markFailed(_ visit: Visit, refused: Bool = false) throws {
        visit.failedAttempts += 1
        visit.isRefused = refused
        try save()
    }

    /// When the newest downloaded visit reached the server.
    func lastReceived() throws -> Date? {
        let ownerID = ownerID
        var newest = FetchDescriptor<Visit>(
            predicate: #Predicate { $0.ownerID == ownerID && $0.receivedAt != nil },
            sortBy: [SortDescriptor(\.receivedAt, order: .reverse)]
        )
        newest.fetchLimit = 1
        return try context.fetch(newest).first?.receivedAt
    }

    /// Visits never change once logged, so there is nothing to merge: add the
    /// ones this phone lacks, and note that the server has the rest.
    func addDownloaded(_ received: [ReceivedVisit]) throws {
        let ownerID = ownerID
        let mine = received.filter { $0.visit.ownerID == ownerID }
        let ids = mine.map(\.visit.id)
        let known = try context.fetch(FetchDescriptor<Visit>(predicate: #Predicate { ids.contains($0.id) }))
        let knownByID = Dictionary(uniqueKeysWithValues: known.map { ($0.id, $0) })
        for item in mine {
            if let visit = knownByID[item.visit.id] {
                visit.syncedAt = visit.syncedAt ?? .now
                visit.receivedAt = item.receivedAt
            } else {
                context.insert(Visit(item))
            }
        }
        try save()
    }

    /// Only for a visit the server refused. Anything it has stays.
    func deleteRefused(_ visit: Visit) throws {
        guard visit.isRefused, visit.syncedAt == nil else { return }
        context.delete(visit)
        try save()
    }

    func addDownloadedPhotos(_ photos: [PhotoPayload], to visit: Visit) throws {
        let known = Set(visit.photos.map(\.id))
        for payload in photos where !known.contains(payload.id) {
            let photo = VisitPhoto(payload)
            context.insert(photo)
            photo.visit = visit
            visit.photoCount += 1
        }
        visit.mayHavePhotosOnServer = false
        try save()
    }

    /// Frees space. They are downloaded again when the visit is next looked at.
    func removePhotos(uploadedBefore date: Date) throws {
        let ownerID = ownerID
        let old = try context.fetch(FetchDescriptor<VisitPhoto>(predicate: #Predicate { $0.ownerID == ownerID && $0.syncedAt != nil }))
            .filter { $0.syncedAt! < date && $0.visit?.isFullySynced == true }
        for photo in old {
            photo.visit?.photoCount -= 1
            photo.visit?.mayHavePhotosOnServer = true
            context.delete(photo)
        }
        if !old.isEmpty { try save() }
    }

    /// Only for a deleted account. Photos go with their visits.
    func deleteEverything() throws {
        for visit in try all() { context.delete(visit) }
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

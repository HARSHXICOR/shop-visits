import Foundation
import SwiftData

enum PhotoKind: String, CaseIterable, Identifiable, Sendable {
    case shelf = "Shelf"
    case shopfront = "Shopfront"
    case bill = "Bill"

    var id: Self { self }

    var systemImage: String {
        switch self {
        case .shelf: "books.vertical"
        case .shopfront: "storefront"
        case .bill: "doc.text"
        }
    }
}

/// A photo taken on a visit. Saved together with the visit, and sent after it.
@Model
final class VisitPhoto {
    @Attribute(.unique) var id: UUID
    var ownerID: String
    var kind: String
    /// Already compressed. Kept in a file next to the database, not inside it.
    @Attribute(.externalStorage) var jpeg: Data
    /// nil until the server has confirmed the photo.
    var syncedAt: Date?
    var visit: Visit?

    init(kind: PhotoKind, jpeg: Data) {
        id = UUID()
        ownerID = ""
        self.kind = kind.rawValue
        self.jpeg = jpeg
    }
}

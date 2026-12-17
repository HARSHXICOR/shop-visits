import Foundation

/// A visit still being typed, kept on disk so it survives the app being killed.
struct VisitDraft: Codable {
    var shopName = ""
    var shopArea = ""
    var outcome: String?
    var note = ""
    var followUpOn: Date
    var items: [ItemDraft] = []
    var collected = ""
    var owedBefore = ""
    var stockNote = ""
    var competitorNote = ""
    var contact = ShopContact()
    var photos: [PhotoDraft] = []
}

/// One user's drafts: one for a new visit, and one for each shop's own form.
struct DraftStore {
    let ownerID: String
    var root = URL.applicationSupportDirectory.appending(path: "Drafts")
    private var folder: URL { root.appending(path: ownerID) }
    private func file(_ shopID: UUID?) -> URL { folder.appending(path: "\(shopID?.uuidString ?? "new").plist") }

    func load(shopID: UUID?) -> VisitDraft? {
        guard let data = try? Data(contentsOf: file(shopID)) else { return nil }
        return try? PropertyListDecoder().decode(VisitDraft.self, from: data)
    }

    /// Best effort: failing to keep a draft must not get in the way of typing.
    func save(_ draft: VisitDraft, shopID: UUID?) {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary // keeps photos as they are
        guard let data = try? encoder.encode(draft) else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: file(shopID), options: .atomic)
    }

    func delete(shopID: UUID?) { try? FileManager.default.removeItem(at: file(shopID)) }
    func deleteAll() { try? FileManager.default.removeItem(at: folder) }
}

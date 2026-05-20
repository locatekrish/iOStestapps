import Foundation

/// File-backed queue of reels the Share Extension has handed to the main app.
/// We use a JSON file in the App Group container so it works from both
/// processes without coordinating a SwiftData store across them.
actor PendingImportStore {
    static let shared = PendingImportStore()

    private let fileURL: URL?
    private let coordinator = NSFileCoordinator()

    init(fileURL: URL? = AppGroup.pendingImportsFileURL) {
        self.fileURL = fileURL
    }

    func enqueue(_ item: PendingImport) throws {
        var items = (try? loadAll()) ?? []
        items.removeAll { $0.urlString == item.urlString }
        items.append(item)
        try save(items)
    }

    func loadAll() throws -> [PendingImport] {
        guard let fileURL, FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
        let data = try Data(contentsOf: fileURL)
        return try JSONDecoder().decode([PendingImport].self, from: data)
    }

    func remove(id: UUID) throws {
        var items = (try? loadAll()) ?? []
        items.removeAll { $0.id == id }
        try save(items)
    }

    func clear() throws {
        try save([])
    }

    private func save(_ items: [PendingImport]) throws {
        guard let fileURL else {
            throw NSError(
                domain: "PendingImportStore",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "App Group container unavailable. Check entitlements."]
            )
        }
        let data = try JSONEncoder().encode(items)
        try data.write(to: fileURL, options: [.atomic])
    }
}

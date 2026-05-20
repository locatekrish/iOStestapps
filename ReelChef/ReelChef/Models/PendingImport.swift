import Foundation

/// A reel queued from the Share Extension for the main app to process.
/// Persisted as JSON in the shared App Group container so the extension
/// can hand work off without spinning up SwiftData.
struct PendingImport: Codable, Identifiable, Hashable {
    var id: UUID
    var urlString: String
    var captionText: String
    var receivedAt: Date

    init(id: UUID = UUID(), urlString: String, captionText: String = "", receivedAt: Date = .now) {
        self.id = id
        self.urlString = urlString
        self.captionText = captionText
        self.receivedAt = receivedAt
    }

    var url: URL? { URL(string: urlString) }
}

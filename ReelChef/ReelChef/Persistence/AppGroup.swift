import Foundation

/// Identifiers shared between the main app and the Share Extension.
/// Update these in lockstep with `project.yml` and your Apple Developer
/// portal config (App Group + iCloud container).
enum AppGroup {
    static let identifier = "group.com.example.reelchef"
    static let cloudKitContainer = "iCloud.com.example.reelchef"
    static let pendingImportsFilename = "pending-imports.json"

    static var containerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier)
    }

    static var pendingImportsFileURL: URL? {
        containerURL?.appendingPathComponent(pendingImportsFilename)
    }
}

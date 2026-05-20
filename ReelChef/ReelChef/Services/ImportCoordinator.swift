import Foundation
import SwiftData
import Observation

/// Coordinates imports from three sources: in-app paste, deep-link URL,
/// and the Share Extension's pending queue. Surfaces progress to the UI
/// via `@Observable`.
@MainActor
@Observable
final class ImportCoordinator {

    struct ActiveImport: Identifiable {
        let id: UUID
        var displayName: String
        var stage: RecipeExtractionService.Stage
    }

    private(set) var activeImports: [ActiveImport] = []
    private(set) var lastError: String?
    private(set) var lastCompletedRecipeID: PersistentIdentifier?

    private var modelContainer: ModelContainer?
    private let extractor = RecipeExtractionService()

    func bind(modelContainer: ModelContainer) {
        self.modelContainer = modelContainer
    }

    func importReel(urlString: String, caption: String = "") async {
        guard let container = modelContainer else { return }
        let url = URL(string: urlString.trimmingCharacters(in: .whitespacesAndNewlines))
        let active = ActiveImport(id: UUID(), displayName: url?.lastPathComponent ?? "reel", stage: .fetchingMetadata)
        activeImports.append(active)

        let context = container.mainContext
        let recipe = await extractor.ingest(sourceURL: url, preSuppliedCaption: caption, in: context) { [weak self] stage in
            Task { @MainActor in
                self?.update(activeID: active.id, stage: stage)
            }
        }
        lastCompletedRecipeID = recipe.persistentModelID
        activeImports.removeAll { $0.id == active.id }
    }

    func importFromShareExtensionURL(_ url: URL) async {
        guard url.scheme == "reelchef" else {
            // Treat as a direct URL paste (e.g., a user shared via system share sheet
            // to a different app that opened ours).
            await importReel(urlString: url.absoluteString)
            return
        }
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        guard let reelURL = components?.queryItems?.first(where: { $0.name == "url" })?.value else { return }
        let caption = components?.queryItems?.first(where: { $0.name == "caption" })?.value ?? ""
        await importReel(urlString: reelURL, caption: caption)
    }

    /// Drain anything the Share Extension dropped into the App Group while
    /// the main app wasn't running.
    func drainPendingShareExtensionImports() async {
        let store = PendingImportStore.shared
        let items = (try? await store.loadAll()) ?? []
        for item in items {
            await importReel(urlString: item.urlString, caption: item.captionText)
            try? await store.remove(id: item.id)
        }
    }

    private func update(activeID: UUID, stage: RecipeExtractionService.Stage) {
        guard let index = activeImports.firstIndex(where: { $0.id == activeID }) else { return }
        activeImports[index].stage = stage
    }
}

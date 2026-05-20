import SwiftUI
import SwiftData

@main
struct ReelChefApp: App {
    @State private var importCoordinator = ImportCoordinator()
    private let container = ModelContainerManager.makeContainer()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(importCoordinator)
                .task {
                    importCoordinator.bind(modelContainer: container)
                    await importCoordinator.drainPendingShareExtensionImports()
                }
                .onOpenURL { url in
                    Task { await importCoordinator.importFromShareExtensionURL(url) }
                }
        }
        .modelContainer(container)
    }
}

import Foundation
import SwiftData

enum ModelContainerManager {
    static let schema = Schema([
        Recipe.self,
        Ingredient.self,
        RecipeStep.self,
        MealPlanEntry.self,
        ShoppingListItem.self,
    ])

    /// CloudKit-synced container. Falls back to a local-only store if CloudKit
    /// can't be set up (running on Simulator without iCloud signed in, or a
    /// dev who hasn't replaced the placeholder container ID yet).
    static func makeContainer(inMemory: Bool = false) -> ModelContainer {
        if inMemory {
            let config = ModelConfiguration(isStoredInMemoryOnly: true)
            return makeContainer(with: config)
        }

        let cloudConfig = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            allowsSave: true,
            cloudKitDatabase: .private(AppGroup.cloudKitContainer)
        )

        if let container = try? ModelContainer(for: schema, configurations: [cloudConfig]) {
            return container
        }

        let localConfig = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            allowsSave: true,
            cloudKitDatabase: .none
        )
        return makeContainer(with: localConfig)
    }

    private static func makeContainer(with config: ModelConfiguration) -> ModelContainer {
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Failed to construct SwiftData ModelContainer: \(error)")
        }
    }
}

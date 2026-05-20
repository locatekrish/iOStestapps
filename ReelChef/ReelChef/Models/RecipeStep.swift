import Foundation
import SwiftData

@Model
final class RecipeStep {
    var id: UUID = UUID()
    var text: String = ""
    var order: Int = 0
    @Attribute(.externalStorage) var frameImageData: Data? = nil
    var timestampSeconds: Double? = nil
    var recipe: Recipe? = nil

    init(
        id: UUID = UUID(),
        text: String,
        order: Int,
        frameImageData: Data? = nil,
        timestampSeconds: Double? = nil,
        recipe: Recipe? = nil
    ) {
        self.id = id
        self.text = text
        self.order = order
        self.frameImageData = frameImageData
        self.timestampSeconds = timestampSeconds
        self.recipe = recipe
    }
}

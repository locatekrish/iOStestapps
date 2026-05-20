import Foundation
import SwiftData

@Model
final class ShoppingListItem {
    var id: UUID = UUID()
    var name: String = ""
    var quantity: Double? = nil
    var unit: String? = nil
    var note: String? = nil
    var isChecked: Bool = false
    var addedAt: Date = Date.now
    var sourceRecipe: Recipe? = nil

    init(
        id: UUID = UUID(),
        name: String,
        quantity: Double? = nil,
        unit: String? = nil,
        note: String? = nil,
        isChecked: Bool = false,
        addedAt: Date = .now,
        sourceRecipe: Recipe? = nil
    ) {
        self.id = id
        self.name = name
        self.quantity = quantity
        self.unit = unit
        self.note = note
        self.isChecked = isChecked
        self.addedAt = addedAt
        self.sourceRecipe = sourceRecipe
    }

    var displayLine: String {
        Ingredient.assemble(name: name, quantity: quantity, unit: unit, note: note)
    }
}

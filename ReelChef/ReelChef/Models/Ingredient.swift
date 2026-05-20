import Foundation
import SwiftData

@Model
final class Ingredient {
    var id: UUID = UUID()
    var name: String = ""
    var quantity: Double? = nil
    var unit: String? = nil
    var note: String? = nil
    var rawText: String = ""
    var order: Int = 0
    var recipe: Recipe? = nil

    init(
        id: UUID = UUID(),
        name: String,
        quantity: Double? = nil,
        unit: String? = nil,
        note: String? = nil,
        rawText: String = "",
        order: Int = 0,
        recipe: Recipe? = nil
    ) {
        self.id = id
        self.name = name
        self.quantity = quantity
        self.unit = unit
        self.note = note
        self.rawText = rawText.isEmpty ? Ingredient.assemble(name: name, quantity: quantity, unit: unit, note: note) : rawText
        self.order = order
        self.recipe = recipe
    }

    static func assemble(name: String, quantity: Double?, unit: String?, note: String?) -> String {
        var parts: [String] = []
        if let quantity {
            parts.append(IngredientNormalizer.formatQuantity(quantity))
        }
        if let unit, !unit.isEmpty { parts.append(unit) }
        parts.append(name)
        var line = parts.joined(separator: " ")
        if let note, !note.isEmpty { line += ", \(note)" }
        return line
    }

    func scaled(by factor: Double) -> String {
        guard let quantity else { return rawText }
        let scaled = quantity * factor
        var parts: [String] = [IngredientNormalizer.formatQuantity(scaled)]
        if let unit, !unit.isEmpty { parts.append(unit) }
        parts.append(name)
        var line = parts.joined(separator: " ")
        if let note, !note.isEmpty { line += ", \(note)" }
        return line
    }
}

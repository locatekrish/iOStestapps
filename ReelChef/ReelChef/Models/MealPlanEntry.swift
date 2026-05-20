import Foundation
import SwiftData

@Model
final class MealPlanEntry {
    var id: UUID = UUID()
    var date: Date = Date.now
    var mealTypeRaw: String = MealType.dinner.rawValue
    var servings: Int = 2
    var notes: String = ""
    var recipe: Recipe? = nil

    init(
        id: UUID = UUID(),
        date: Date,
        mealType: MealType,
        servings: Int = 2,
        notes: String = "",
        recipe: Recipe? = nil
    ) {
        self.id = id
        self.date = Calendar.current.startOfDay(for: date)
        self.mealTypeRaw = mealType.rawValue
        self.servings = servings
        self.notes = notes
        self.recipe = recipe
    }

    var mealType: MealType {
        get { MealType(rawValue: mealTypeRaw) ?? .dinner }
        set { mealTypeRaw = newValue.rawValue }
    }
}

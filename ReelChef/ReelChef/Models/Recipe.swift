import Foundation
import SwiftData

@Model
final class Recipe {
    var id: UUID = UUID()
    var title: String = "Untitled Recipe"
    var summary: String = ""
    var sourceURLString: String? = nil
    var sourceThumbnailURLString: String? = nil
    var captionText: String = ""
    var transcript: String = ""
    var onScreenText: String = ""
    var difficultyRaw: String = Difficulty.medium.rawValue
    var cuisineRaw: String = Cuisine.unspecified.rawValue
    var mealTypeRaw: String = MealType.dinner.rawValue
    var dietaryTagsRaw: [String] = []
    var prepMinutes: Int = 0
    var cookMinutes: Int = 0
    var servings: Int = 2
    var isFavorite: Bool = false
    @Attribute(.externalStorage) var thumbnailData: Data? = nil
    var createdAt: Date = Date.now
    var updatedAt: Date = Date.now
    var extractionStatusRaw: String = ExtractionStatus.completed.rawValue
    var extractionError: String? = nil

    @Relationship(deleteRule: .cascade, inverse: \Ingredient.recipe)
    var ingredients: [Ingredient]? = []

    @Relationship(deleteRule: .cascade, inverse: \RecipeStep.recipe)
    var steps: [RecipeStep]? = []

    init(
        id: UUID = UUID(),
        title: String = "Untitled Recipe",
        summary: String = "",
        sourceURLString: String? = nil,
        sourceThumbnailURLString: String? = nil,
        captionText: String = "",
        transcript: String = "",
        onScreenText: String = "",
        difficulty: Difficulty = .medium,
        cuisine: Cuisine = .unspecified,
        mealType: MealType = .dinner,
        dietaryTags: [DietaryTag] = [],
        prepMinutes: Int = 0,
        cookMinutes: Int = 0,
        servings: Int = 2,
        isFavorite: Bool = false,
        thumbnailData: Data? = nil,
        createdAt: Date = .now,
        updatedAt: Date = .now,
        extractionStatus: ExtractionStatus = .queued,
        extractionError: String? = nil
    ) {
        self.id = id
        self.title = title
        self.summary = summary
        self.sourceURLString = sourceURLString
        self.sourceThumbnailURLString = sourceThumbnailURLString
        self.captionText = captionText
        self.transcript = transcript
        self.onScreenText = onScreenText
        self.difficultyRaw = difficulty.rawValue
        self.cuisineRaw = cuisine.rawValue
        self.mealTypeRaw = mealType.rawValue
        self.dietaryTagsRaw = dietaryTags.map(\.rawValue)
        self.prepMinutes = prepMinutes
        self.cookMinutes = cookMinutes
        self.servings = servings
        self.isFavorite = isFavorite
        self.thumbnailData = thumbnailData
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.extractionStatusRaw = extractionStatus.rawValue
        self.extractionError = extractionError
    }

    var difficulty: Difficulty {
        get { Difficulty(rawValue: difficultyRaw) ?? .medium }
        set { difficultyRaw = newValue.rawValue }
    }
    var cuisine: Cuisine {
        get { Cuisine(rawValue: cuisineRaw) ?? .unspecified }
        set { cuisineRaw = newValue.rawValue }
    }
    var mealType: MealType {
        get { MealType(rawValue: mealTypeRaw) ?? .dinner }
        set { mealTypeRaw = newValue.rawValue }
    }
    var dietaryTags: [DietaryTag] {
        get { dietaryTagsRaw.compactMap(DietaryTag.init(rawValue:)) }
        set { dietaryTagsRaw = newValue.map(\.rawValue) }
    }
    var extractionStatus: ExtractionStatus {
        get { ExtractionStatus(rawValue: extractionStatusRaw) ?? .completed }
        set { extractionStatusRaw = newValue.rawValue }
    }

    var totalMinutes: Int { prepMinutes + cookMinutes }
    var sourceURL: URL? { sourceURLString.flatMap(URL.init(string:)) }
    var ingredientList: [Ingredient] { ingredients ?? [] }
    var stepList: [RecipeStep] { steps ?? [] }
}

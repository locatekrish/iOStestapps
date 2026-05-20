import Foundation

struct RecipeFilters: Equatable {
    var cuisines: Set<Cuisine> = []
    var mealTypes: Set<MealType> = []
    var difficulties: Set<Difficulty> = []
    var dietaryTags: Set<DietaryTag> = []
    var maxTotalMinutes: Int? = nil
    var favoritesOnly: Bool = false

    var activeCount: Int {
        var count = 0
        if !cuisines.isEmpty { count += 1 }
        if !mealTypes.isEmpty { count += 1 }
        if !difficulties.isEmpty { count += 1 }
        if !dietaryTags.isEmpty { count += 1 }
        if maxTotalMinutes != nil { count += 1 }
        if favoritesOnly { count += 1 }
        return count
    }

    func apply(to recipes: [Recipe]) -> [Recipe] {
        recipes.filter { recipe in
            if !cuisines.isEmpty && !cuisines.contains(recipe.cuisine) { return false }
            if !mealTypes.isEmpty && !mealTypes.contains(recipe.mealType) { return false }
            if !difficulties.isEmpty && !difficulties.contains(recipe.difficulty) { return false }
            if !dietaryTags.isEmpty {
                let recipeSet = Set(recipe.dietaryTags)
                if dietaryTags.intersection(recipeSet) != dietaryTags { return false }
            }
            if let maxTotalMinutes, recipe.totalMinutes > maxTotalMinutes { return false }
            if favoritesOnly && !recipe.isFavorite { return false }
            return true
        }
    }
}

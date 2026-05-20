import Foundation

enum Difficulty: String, Codable, CaseIterable, Identifiable, Hashable {
    case easy, medium, hard
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .easy: return "Easy"
        case .medium: return "Medium"
        case .hard: return "Hard"
        }
    }
}

enum MealType: String, Codable, CaseIterable, Identifiable, Hashable {
    case breakfast, lunch, dinner, snack, dessert, drink, side
    var id: String { rawValue }
    var displayName: String { rawValue.capitalized }
    var symbol: String {
        switch self {
        case .breakfast: return "sun.haze"
        case .lunch:     return "fork.knife"
        case .dinner:    return "moon.stars"
        case .snack:     return "popcorn"
        case .dessert:   return "birthday.cake"
        case .drink:     return "cup.and.saucer"
        case .side:      return "leaf"
        }
    }
}

enum Cuisine: String, Codable, CaseIterable, Identifiable, Hashable {
    case unspecified, american, italian, mexican, indian, chinese, japanese,
         korean, thai, vietnamese, mediterranean, middleEastern, french,
         spanish, greek, ethiopian, caribbean, fusion, other

    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .unspecified:   return "Unspecified"
        case .middleEastern: return "Middle Eastern"
        default:             return rawValue.capitalized
        }
    }
}

enum DietaryTag: String, Codable, CaseIterable, Identifiable, Hashable {
    case vegetarian, vegan, glutenFree, dairyFree, nutFree, lowCarb,
         highProtein, keto, paleo, halal, kosher, pescatarian

    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .glutenFree:  return "Gluten-Free"
        case .dairyFree:   return "Dairy-Free"
        case .nutFree:     return "Nut-Free"
        case .lowCarb:     return "Low-Carb"
        case .highProtein: return "High-Protein"
        default:           return rawValue.capitalized
        }
    }
}

enum ExtractionStatus: String, Codable {
    case queued, processing, completed, failed
}

enum RecipeSort: String, CaseIterable, Identifiable {
    case recentlyAdded, alphabetical, totalTime, favoritesFirst
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .recentlyAdded:  return "Recently Added"
        case .alphabetical:   return "A → Z"
        case .totalTime:      return "Quickest First"
        case .favoritesFirst: return "Favorites First"
        }
    }
}

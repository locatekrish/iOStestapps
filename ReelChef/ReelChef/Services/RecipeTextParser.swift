import Foundation
import NaturalLanguage

/// Heuristic recipe parser that consumes a caption (and optional transcript /
/// OCR text) and emits a structured recipe scaffold. Lives behind a single
/// entry point so a future model-backed parser can replace it cleanly.
struct RecipeTextParser {

    struct Result {
        var title: String
        var summary: String
        var ingredients: [Ingredient]
        var steps: [RecipeStep]
        var difficulty: Difficulty
        var cuisine: Cuisine
        var mealType: MealType
        var dietaryTags: [DietaryTag]
        var prepMinutes: Int
        var cookMinutes: Int
        var servings: Int
    }

    func parse(caption: String, transcript: String = "", onScreenText: String = "") -> Result {
        let combined = [caption, onScreenText, transcript]
            .filter { !$0.isEmpty }
            .joined(separator: "\n\n")
        let lines = normalize(combined)

        let sections = sectionize(lines: lines)
        let ingredients = ingredients(from: sections.ingredientLines)
        let steps = steps(from: sections.stepLines, fallback: sections.otherLines)
        let title = inferTitle(from: caption, fallback: sections.otherLines)
        let summary = inferSummary(caption: caption, sections: sections)

        let (prep, cook) = parseTimes(in: combined)
        let servings = parseServings(in: combined)

        return Result(
            title: title,
            summary: summary,
            ingredients: ingredients,
            steps: steps,
            difficulty: inferDifficulty(steps: steps, totalMinutes: prep + cook),
            cuisine: inferCuisine(in: combined),
            mealType: inferMealType(in: combined),
            dietaryTags: inferDietaryTags(in: combined),
            prepMinutes: prep,
            cookMinutes: cook,
            servings: servings
        )
    }

    // MARK: - Cleanup

    private func normalize(_ text: String) -> [String] {
        text
            .replacingOccurrences(of: "\r", with: "")
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    // MARK: - Sectionizing

    private struct Sections {
        var ingredientLines: [String] = []
        var stepLines: [String] = []
        var otherLines: [String] = []
    }

    private enum SectionKind { case ingredients, steps, other }

    private func sectionize(lines: [String]) -> Sections {
        var current: SectionKind = .other
        var sections = Sections()
        for line in lines {
            let lower = line.lowercased()
            if isIngredientsHeader(lower) { current = .ingredients; continue }
            if isStepsHeader(lower) { current = .steps; continue }
            if isOtherHeader(lower) { current = .other; continue }

            switch current {
            case .ingredients: sections.ingredientLines.append(line)
            case .steps:       sections.stepLines.append(line)
            case .other:
                if looksLikeIngredient(line) { sections.ingredientLines.append(line) }
                else if looksLikeStep(line)  { sections.stepLines.append(line) }
                else                          { sections.otherLines.append(line) }
            }
        }
        return sections
    }

    private func isIngredientsHeader(_ lower: String) -> Bool {
        ["ingredients", "what you need", "you'll need", "you will need", "shopping list"]
            .contains { lower.hasPrefix($0) || lower == $0 || lower == "\($0):" }
    }
    private func isStepsHeader(_ lower: String) -> Bool {
        ["instructions", "steps", "method", "directions", "how to make", "preparation", "prep", "recipe"]
            .contains { lower.hasPrefix($0) || lower == $0 || lower == "\($0):" }
    }
    private func isOtherHeader(_ lower: String) -> Bool {
        ["notes", "tips", "tags", "credits"].contains { lower.hasPrefix($0) }
    }

    private func looksLikeIngredient(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: CharacterSet(charactersIn: "•-*–—·●◦‣⁃> \t"))
        if let firstToken = trimmed.split(whereSeparator: { $0.isWhitespace }).first {
            if Double(firstToken) != nil { return true }
            if firstToken.contains("/") { return true }
            if let ch = firstToken.first, IngredientNormalizer.vulgarFractions[ch] != nil { return true }
            let lower = firstToken.lowercased()
            if IngredientNormalizer.unitAliases[lower] != nil { return true }
        }
        return false
    }

    private func looksLikeStep(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        let numericLead = trimmed.range(of: #"^\d+\s*[\.\):]"#, options: .regularExpression) != nil
        if numericLead { return true }
        let stepVerbs = ["mix", "stir", "add", "heat", "cook", "bake", "fry", "boil", "simmer",
                         "preheat", "whisk", "fold", "knead", "marinate", "season", "serve",
                         "garnish", "drain", "rinse", "chop", "dice", "slice", "blend", "pour"]
        let lower = trimmed.lowercased()
        return stepVerbs.contains { lower.hasPrefix($0 + " ") }
    }

    // MARK: - Ingredients

    private func ingredients(from lines: [String]) -> [Ingredient] {
        var out: [Ingredient] = []
        var seen: Set<String> = []
        for (index, line) in lines.enumerated() {
            guard let parsed = IngredientNormalizer.parse(line) else { continue }
            let key = parsed.name.lowercased()
            if seen.contains(key) { continue }
            seen.insert(key)
            out.append(Ingredient(
                name: parsed.name,
                quantity: parsed.quantity,
                unit: parsed.unit,
                note: parsed.note,
                rawText: line,
                order: index
            ))
        }
        return out
    }

    // MARK: - Steps

    private func steps(from lines: [String], fallback: [String]) -> [RecipeStep] {
        let source = lines.isEmpty ? fallback.filter(looksLikeStep) : lines
        if source.isEmpty { return [] }
        return source.enumerated().compactMap { (index, raw) in
            let cleaned = raw
                .replacingOccurrences(of: #"^\d+\s*[\.\):]\s*"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: CharacterSet(charactersIn: "•-*–—·●◦‣⁃> \t"))
            guard !cleaned.isEmpty else { return nil }
            return RecipeStep(text: cleaned, order: index)
        }
    }

    // MARK: - Title + summary

    private func inferTitle(from caption: String, fallback: [String]) -> String {
        if let line = caption.split(whereSeparator: { $0.isNewline }).first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) {
            let cleaned = line.trimmingCharacters(in: .whitespaces)
            if cleaned.count <= 80 { return stripHashtags(cleaned) }
            return stripHashtags(String(cleaned.prefix(80))) + "…"
        }
        if let first = fallback.first { return stripHashtags(first) }
        return "Untitled Recipe"
    }

    private func inferSummary(caption: String, sections: Sections) -> String {
        let candidates = sections.otherLines.filter { $0.count > 30 && $0.count < 240 }
        if let summary = candidates.first { return stripHashtags(summary) }
        let cleanedCaption = stripHashtags(caption)
        return String(cleanedCaption.prefix(200))
    }

    private func stripHashtags(_ s: String) -> String {
        s.replacingOccurrences(of: #"#[\p{L}0-9_]+"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\s{2,}"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Times + servings

    private func parseTimes(in text: String) -> (prep: Int, cook: Int) {
        let prep = matchMinutes(in: text, keywords: ["prep", "preparation"])
        let cook = matchMinutes(in: text, keywords: ["cook", "bake", "cooking", "baking", "total"])
        return (prep, cook)
    }

    private func matchMinutes(in text: String, keywords: [String]) -> Int {
        for keyword in keywords {
            let pattern = #"(?i)\#(keyword)[^0-9]{0,12}(\d{1,3})\s*(?:min|minutes|mins|m)\b"#
            if let range = text.range(of: pattern, options: .regularExpression) {
                let chunk = text[range]
                if let num = chunk.range(of: #"\d{1,3}"#, options: .regularExpression),
                   let value = Int(chunk[num]) {
                    return value
                }
            }
        }
        return 0
    }

    private func parseServings(in text: String) -> Int {
        let pattern = #"(?i)(serves|servings|yields|makes)[^0-9]{0,8}(\d{1,3})"#
        if let range = text.range(of: pattern, options: .regularExpression) {
            let chunk = text[range]
            if let num = chunk.range(of: #"\d{1,3}"#, options: .regularExpression),
               let value = Int(chunk[num]) {
                return max(1, value)
            }
        }
        return 2
    }

    // MARK: - Classification

    private func inferDifficulty(steps: [RecipeStep], totalMinutes: Int) -> Difficulty {
        switch (steps.count, totalMinutes) {
        case (0...5, 0...25): return .easy
        case (_, 0...60):     return .medium
        default:              return .hard
        }
    }

    private static let cuisineKeywords: [Cuisine: [String]] = [
        .italian: ["pasta", "pizza", "risotto", "italian", "parmesan", "pesto", "carbonara", "ravioli"],
        .mexican: ["taco", "burrito", "salsa", "guacamole", "enchilada", "quesadilla", "mexican", "tortilla"],
        .indian: ["curry", "masala", "biryani", "naan", "indian", "tikka", "paneer", "dal", "tandoori"],
        .chinese: ["wok", "stir-fry", "stir fry", "chinese", "soy sauce", "bok choy", "szechuan", "dim sum"],
        .japanese: ["sushi", "ramen", "miso", "japanese", "tempura", "udon", "teriyaki", "matcha"],
        .korean: ["kimchi", "korean", "bulgogi", "gochujang", "bibimbap", "tteokbokki"],
        .thai: ["thai", "pad thai", "tom yum", "coconut milk", "green curry"],
        .vietnamese: ["pho", "banh mi", "vietnamese", "spring roll"],
        .mediterranean: ["mediterranean", "tzatziki", "hummus", "feta", "olive"],
        .middleEastern: ["shawarma", "falafel", "tahini", "kebab", "middle eastern", "lebanese"],
        .french: ["french", "beurre", "baguette", "ratatouille", "croissant", "soufflé"],
        .spanish: ["paella", "tapas", "chorizo", "spanish"],
        .greek: ["greek", "gyro", "souvlaki", "moussaka"],
        .ethiopian: ["injera", "ethiopian", "berbere"],
        .caribbean: ["jerk", "caribbean", "jamaican", "plantain"],
        .american: ["burger", "bbq", "mac and cheese", "american", "cornbread"],
    ]

    private func inferCuisine(in text: String) -> Cuisine {
        let lower = text.lowercased()
        for (cuisine, words) in Self.cuisineKeywords {
            if words.contains(where: { lower.contains($0) }) { return cuisine }
        }
        return .unspecified
    }

    private func inferMealType(in text: String) -> MealType {
        let lower = text.lowercased()
        if ["breakfast", "pancake", "omelette", "granola", "smoothie bowl", "brunch"].contains(where: lower.contains) { return .breakfast }
        if ["dessert", "cake", "cookie", "brownie", "ice cream", "pudding", "tart"].contains(where: lower.contains) { return .dessert }
        if ["snack", "popcorn", "dip", "chips"].contains(where: lower.contains) { return .snack }
        if ["cocktail", "smoothie", "latte", "tea", "coffee", "drink"].contains(where: lower.contains) { return .drink }
        if ["salad side", "side dish", "side"].contains(where: lower.contains) { return .side }
        if ["lunch", "sandwich", "wrap"].contains(where: lower.contains) { return .lunch }
        return .dinner
    }

    private func inferDietaryTags(in text: String) -> [DietaryTag] {
        let lower = text.lowercased()
        var tags: Set<DietaryTag> = []
        if lower.contains("vegan") { tags.insert(.vegan); tags.insert(.vegetarian) }
        else if lower.contains("vegetarian") || lower.contains("veggie") { tags.insert(.vegetarian) }
        if lower.contains("gluten-free") || lower.contains("gluten free") || lower.contains("gf") { tags.insert(.glutenFree) }
        if lower.contains("dairy-free") || lower.contains("dairy free") { tags.insert(.dairyFree) }
        if lower.contains("nut-free") || lower.contains("nut free") { tags.insert(.nutFree) }
        if lower.contains("keto") { tags.insert(.keto); tags.insert(.lowCarb) }
        if lower.contains("paleo") { tags.insert(.paleo) }
        if lower.contains("high protein") || lower.contains("high-protein") { tags.insert(.highProtein) }
        if lower.contains("halal") { tags.insert(.halal) }
        if lower.contains("kosher") { tags.insert(.kosher) }
        if lower.contains("pescatarian") { tags.insert(.pescatarian) }
        return Array(tags).sorted { $0.rawValue < $1.rawValue }
    }
}

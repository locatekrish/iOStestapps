import Foundation

/// Parses and normalizes free-text ingredient strings into structured pieces.
/// Handles fractions ("1/2 cup"), unicode vulgar fractions ("½ cup"),
/// mixed numbers ("1 1/2 tsp"), and common units. This is deliberately
/// heuristic — easy to swap for an LLM-backed parser later.
enum IngredientNormalizer {

    static let unitAliases: [String: String] = [
        "tsp": "tsp", "teaspoon": "tsp", "teaspoons": "tsp",
        "tbsp": "tbsp", "tablespoon": "tbsp", "tablespoons": "tbsp", "tbs": "tbsp",
        "c": "cup", "cup": "cup", "cups": "cup",
        "oz": "oz", "ounce": "oz", "ounces": "oz",
        "lb": "lb", "lbs": "lb", "pound": "lb", "pounds": "lb",
        "g": "g", "gram": "g", "grams": "g",
        "kg": "kg", "kilogram": "kg", "kilograms": "kg",
        "ml": "ml", "milliliter": "ml", "milliliters": "ml", "millilitre": "ml",
        "l": "L", "liter": "L", "liters": "L", "litre": "L",
        "pinch": "pinch", "dash": "dash",
        "clove": "clove", "cloves": "clove",
        "slice": "slice", "slices": "slice",
        "stick": "stick", "sticks": "stick",
        "can": "can", "cans": "can",
        "pkg": "pkg", "package": "pkg", "packages": "pkg",
    ]

    static let vulgarFractions: [Character: Double] = [
        "½": 0.5, "⅓": 1.0/3, "⅔": 2.0/3,
        "¼": 0.25, "¾": 0.75,
        "⅕": 0.2, "⅖": 0.4, "⅗": 0.6, "⅘": 0.8,
        "⅙": 1.0/6, "⅚": 5.0/6,
        "⅛": 0.125, "⅜": 0.375, "⅝": 0.625, "⅞": 0.875,
    ]

    struct Parsed {
        var quantity: Double?
        var unit: String?
        var name: String
        var note: String?
    }

    static func parse(_ line: String) -> Parsed? {
        let trimmed = line
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "•-*–—·●◦‣⁃> \t"))
        guard !trimmed.isEmpty else { return nil }

        var working = trimmed
        var note: String?
        if let commaRange = working.range(of: ",") {
            note = String(working[commaRange.upperBound...]).trimmingCharacters(in: .whitespaces)
            working = String(working[..<commaRange.lowerBound]).trimmingCharacters(in: .whitespaces)
        }

        var tokens = working.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard !tokens.isEmpty else { return nil }

        var quantity: Double?
        var consumed = 0

        if let q = readQuantity(tokens: tokens, startingAt: 0, advanced: &consumed) {
            quantity = q
            tokens.removeFirst(consumed)
        }

        var unit: String?
        if let first = tokens.first {
            let lower = first.lowercased().trimmingCharacters(in: .punctuationCharacters)
            if let canonical = unitAliases[lower] {
                unit = canonical
                tokens.removeFirst()
            }
        }

        let name = tokens.joined(separator: " ").trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return nil }
        return Parsed(quantity: quantity, unit: unit, name: name, note: note?.isEmpty == true ? nil : note)
    }

    /// Reads one of: "2", "1/2", "1 1/2", "½", "1 ½" from the head of `tokens`.
    private static func readQuantity(tokens: [String], startingAt index: Int, advanced: inout Int) -> Double? {
        guard index < tokens.count else { return nil }
        var i = index
        var total: Double = 0
        var matched = false

        if let n = numericToken(tokens[i]) {
            total += n
            matched = true
            i += 1
            if i < tokens.count, let frac = fractionalToken(tokens[i]) {
                total += frac
                i += 1
            }
        } else if let frac = fractionalToken(tokens[i]) {
            total = frac
            matched = true
            i += 1
        }
        guard matched else { advanced = 0; return nil }
        advanced = i - index
        return total
    }

    private static func numericToken(_ token: String) -> Double? {
        // Plain integer/decimal like "2", "1.5"
        if let d = Double(token.replacingOccurrences(of: ",", with: ".")) { return d }
        return nil
    }

    private static func fractionalToken(_ token: String) -> Double? {
        if let single = token.first, token.count == 1, let value = vulgarFractions[single] {
            return value
        }
        let parts = token.split(separator: "/")
        if parts.count == 2, let num = Double(parts[0]), let den = Double(parts[1]), den != 0 {
            return num / den
        }
        // Mixed unicode "1½" written as one token
        if let head = token.first, let last = token.last, vulgarFractions[last] != nil, head.isNumber {
            let whole = Double(token.dropLast()) ?? 0
            return whole + (vulgarFractions[last] ?? 0)
        }
        return nil
    }

    static func formatQuantity(_ value: Double) -> String {
        if value == 0 { return "0" }
        let whole = Int(value)
        let frac = value - Double(whole)
        let fractionString: String? = {
            for (char, val) in vulgarFractions where abs(frac - val) < 0.02 {
                return String(char)
            }
            return nil
        }()
        if abs(frac) < 0.02 { return "\(whole)" }
        if whole == 0, let fractionString { return fractionString }
        if let fractionString { return "\(whole)\(fractionString)" }
        return String(format: "%g", value)
    }
}

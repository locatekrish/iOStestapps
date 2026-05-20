import SwiftUI
import SwiftData

struct MealPlanView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \MealPlanEntry.date) private var entries: [MealPlanEntry]
    @State private var weekOffset: Int = 0
    @State private var addingForDate: Date?

    private var weekDates: [Date] {
        let calendar = Calendar.current
        guard let weekStart = calendar.dateInterval(of: .weekOfYear, for: .now)?.start,
              let shifted = calendar.date(byAdding: .day, value: weekOffset * 7, to: weekStart) else { return [] }
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: shifted) }
    }

    var body: some View {
        List {
            ForEach(weekDates, id: \.self) { date in
                Section {
                    let dayEntries = entriesFor(date: date)
                    if dayEntries.isEmpty {
                        Text("Nothing planned")
                            .foregroundStyle(.tertiary)
                            .font(.callout)
                    } else {
                        ForEach(dayEntries) { entry in
                            MealPlanRow(entry: entry)
                        }
                        .onDelete { offsets in delete(offsets: offsets, in: dayEntries) }
                    }
                    Button {
                        addingForDate = date
                    } label: {
                        Label("Add recipe", systemImage: "plus.circle")
                    }
                    .font(.callout)
                } header: {
                    HStack {
                        Text(dateHeader(date))
                            .textCase(nil)
                            .font(.headline)
                        Spacer()
                        if Calendar.current.isDateInToday(date) {
                            Text("Today")
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 8).padding(.vertical, 2)
                                .background(Color.accentColor.opacity(0.2), in: Capsule())
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Meal Plan")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { weekOffset -= 1 } label: { Image(systemName: "chevron.left") }
            }
            ToolbarItem(placement: .principal) {
                Text(weekTitle).font(.headline)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { weekOffset += 1 } label: { Image(systemName: "chevron.right") }
            }
        }
        .sheet(item: $addingForDate.asIdentifiable) { wrapper in
            RecipePickerSheet { recipe, mealType in
                let entry = MealPlanEntry(date: wrapper.value, mealType: mealType, servings: recipe.servings, recipe: recipe)
                context.insert(entry)
                try? context.save()
                addingForDate = nil
            }
        }
    }

    private var weekTitle: String {
        guard let first = weekDates.first, let last = weekDates.last else { return "Meal Plan" }
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return "\(formatter.string(from: first)) – \(formatter.string(from: last))"
    }

    private func dateHeader(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMM d"
        return formatter.string(from: date)
    }

    private func entriesFor(date: Date) -> [MealPlanEntry] {
        let start = Calendar.current.startOfDay(for: date)
        return entries.filter { Calendar.current.isDate($0.date, inSameDayAs: start) }
            .sorted { lhs, rhs in
                mealOrder(lhs.mealType) < mealOrder(rhs.mealType)
            }
    }

    private func mealOrder(_ type: MealType) -> Int {
        switch type {
        case .breakfast: return 0
        case .lunch:     return 1
        case .snack:     return 2
        case .dinner:    return 3
        case .side:      return 4
        case .dessert:   return 5
        case .drink:     return 6
        }
    }

    private func delete(offsets: IndexSet, in entries: [MealPlanEntry]) {
        for index in offsets.sorted(by: >) { context.delete(entries[index]) }
        try? context.save()
    }
}

private struct MealPlanRow: View {
    let entry: MealPlanEntry
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: entry.mealType.symbol)
                .foregroundStyle(Color.accentColor)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.recipe?.title ?? "Removed recipe")
                    .font(.callout)
                HStack(spacing: 6) {
                    Text(entry.mealType.displayName)
                    Text("•")
                    Text("\(entry.servings) servings")
                }
                .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }
    }
}

private struct RecipePickerSheet: View {
    @Query(sort: \Recipe.title) private var recipes: [Recipe]
    @Environment(\.dismiss) private var dismiss
    @State private var mealType: MealType = .dinner
    var onPick: (Recipe, MealType) -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Meal", selection: $mealType) {
                    ForEach(MealType.allCases) { Text($0.displayName).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding()

                List(recipes) { recipe in
                    Button {
                        onPick(recipe, mealType)
                        dismiss()
                    } label: {
                        HStack {
                            Text(recipe.title)
                            Spacer()
                            Text("\(recipe.totalMinutes)m").foregroundStyle(.secondary).font(.caption)
                        }
                    }
                }
            }
            .navigationTitle("Pick a recipe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Cancel") { dismiss() } }
            }
        }
    }
}

private struct DateIdentifiable: Identifiable {
    let id = UUID()
    let value: Date
}

private extension Binding where Value == Date? {
    var asIdentifiable: Binding<DateIdentifiable?> {
        Binding<DateIdentifiable?>(
            get: { wrappedValue.map(DateIdentifiable.init) },
            set: { wrappedValue = $0?.value }
        )
    }
}

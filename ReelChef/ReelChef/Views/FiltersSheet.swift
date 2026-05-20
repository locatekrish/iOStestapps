import SwiftUI

struct FiltersSheet: View {
    @Binding var filters: RecipeFilters
    @Environment(\.dismiss) private var dismiss

    private let timeOptions: [(label: String, value: Int?)] = [
        ("Any time", nil), ("≤ 15 min", 15), ("≤ 30 min", 30),
        ("≤ 45 min", 45), ("≤ 60 min", 60), ("≤ 90 min", 90),
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Favorites only", isOn: $filters.favoritesOnly)
                }

                Section("Total time") {
                    Picker("Max total time", selection: $filters.maxTotalMinutes) {
                        ForEach(timeOptions, id: \.label) { option in
                            Text(option.label).tag(option.value)
                        }
                    }
                }

                Section("Cuisine") {
                    multiSelectChips(values: Cuisine.allCases.filter { $0 != .unspecified }, selection: $filters.cuisines, label: \.displayName)
                }
                Section("Meal type") {
                    multiSelectChips(values: MealType.allCases, selection: $filters.mealTypes, label: \.displayName)
                }
                Section("Difficulty") {
                    multiSelectChips(values: Difficulty.allCases, selection: $filters.difficulties, label: \.displayName)
                }
                Section("Dietary") {
                    multiSelectChips(values: DietaryTag.allCases, selection: $filters.dietaryTags, label: \.displayName)
                }
            }
            .navigationTitle("Filters")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Clear") { filters = RecipeFilters() }
                        .disabled(filters.activeCount == 0)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.fontWeight(.semibold)
                }
            }
        }
    }

    @ViewBuilder
    private func multiSelectChips<Value: Hashable & Identifiable>(
        values: [Value],
        selection: Binding<Set<Value>>,
        label: KeyPath<Value, String>
    ) -> some View {
        FlowLayout(spacing: 8) {
            ForEach(values) { value in
                let selected = selection.wrappedValue.contains(value)
                Button {
                    if selected { selection.wrappedValue.remove(value) }
                    else        { selection.wrappedValue.insert(value) }
                } label: {
                    Text(value[keyPath: label])
                        .font(.callout)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(selected ? Color.accentColor.opacity(0.2) : Color.secondary.opacity(0.1),
                                    in: Capsule())
                        .foregroundStyle(selected ? Color.accentColor : .primary)
                        .overlay(Capsule().stroke(selected ? Color.accentColor : .clear, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Simple wrapping HStack for chip layouts.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var width: CGFloat = 0
        var height: CGFloat = 0
        var rowWidth: CGFloat = 0
        var rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if rowWidth + size.width > maxWidth {
                width = max(width, rowWidth)
                height += rowHeight + spacing
                rowWidth = size.width + spacing
                rowHeight = size.height
            } else {
                rowWidth += size.width + spacing
                rowHeight = max(rowHeight, size.height)
            }
        }
        width = max(width, rowWidth)
        height += rowHeight
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

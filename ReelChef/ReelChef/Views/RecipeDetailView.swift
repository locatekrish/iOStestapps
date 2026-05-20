import SwiftUI
import SwiftData

struct RecipeDetailView: View {
    @Bindable var recipe: Recipe
    @Environment(\.modelContext) private var context
    @State private var servingsOverride: Int?
    @State private var showShoppingConfirmation = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                summarySection
                metaChips
                ingredientsSection
                stepsSection
                sourceFooter
            }
            .padding(.horizontal)
            .padding(.bottom, 32)
        }
        .navigationTitle(recipe.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    recipe.isFavorite.toggle()
                    try? context.save()
                } label: {
                    Image(systemName: recipe.isFavorite ? "heart.fill" : "heart")
                        .foregroundStyle(recipe.isFavorite ? .pink : .primary)
                }
            }
        }
        .alert("Added to shopping list", isPresented: $showShoppingConfirmation) {
            Button("OK", role: .cancel) {}
        }
    }

    private var scaleFactor: Double {
        guard let servingsOverride else { return 1 }
        guard recipe.servings > 0 else { return 1 }
        return Double(servingsOverride) / Double(recipe.servings)
    }

    private var header: some View {
        ZStack(alignment: .bottomLeading) {
            ThumbnailView(data: recipe.thumbnailData, size: nil, cornerRadius: 18)
                .frame(maxWidth: .infinity)
                .frame(height: 220)
                .clipped()
            LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .top, endPoint: .bottom)
                .clipShape(RoundedRectangle(cornerRadius: 18))
                .frame(height: 220)
            VStack(alignment: .leading, spacing: 4) {
                Text(recipe.cuisine.displayName.uppercased())
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white.opacity(0.85))
                Text(recipe.title)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(3)
            }
            .padding()
        }
    }

    @ViewBuilder
    private var summarySection: some View {
        if !recipe.summary.isEmpty {
            Text(recipe.summary).font(.callout).foregroundStyle(.secondary)
        }
    }

    private var metaChips: some View {
        FlowLayout(spacing: 8) {
            chip(systemImage: "clock", text: "\(recipe.totalMinutes) min total")
            chip(systemImage: "timer", text: "Prep \(recipe.prepMinutes)m / Cook \(recipe.cookMinutes)m")
            chip(systemImage: "flame", text: recipe.difficulty.displayName)
            chip(systemImage: recipe.mealType.symbol, text: recipe.mealType.displayName)
            ForEach(recipe.dietaryTags) { tag in
                chip(systemImage: "leaf", text: tag.displayName)
            }
        }
    }

    private func chip(systemImage: String, text: String) -> some View {
        Label(text, systemImage: systemImage)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(Color.secondary.opacity(0.12), in: Capsule())
    }

    @ViewBuilder
    private var ingredientsSection: some View {
        if !recipe.ingredientList.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Ingredients").font(.title3.weight(.semibold))
                    Spacer()
                    Stepper(
                        value: Binding(
                            get: { servingsOverride ?? recipe.servings },
                            set: { servingsOverride = $0 }
                        ),
                        in: 1...32
                    ) {
                        Text("\(servingsOverride ?? recipe.servings) servings")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .fixedSize()
                }

                ForEach(recipe.ingredientList.sorted(by: { $0.order < $1.order })) { ingredient in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Image(systemName: "circle")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                        Text(ingredient.scaled(by: scaleFactor))
                            .font(.callout)
                        Spacer()
                    }
                }

                Button {
                    addAllToShoppingList()
                } label: {
                    Label("Add all to shopping list", systemImage: "cart.badge.plus")
                }
                .buttonStyle(.bordered)
                .padding(.top, 4)
            }
            .padding()
            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
        }
    }

    @ViewBuilder
    private var stepsSection: some View {
        if !recipe.stepList.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Steps").font(.title3.weight(.semibold))
                ForEach(Array(recipe.stepList.sorted(by: { $0.order < $1.order }).enumerated()), id: \.element.id) { index, step in
                    HStack(alignment: .top, spacing: 12) {
                        ZStack {
                            Circle().fill(Color.accentColor.opacity(0.18))
                            Text("\(index + 1)").font(.callout.weight(.bold))
                                .foregroundStyle(Color.accentColor)
                        }
                        .frame(width: 30, height: 30)

                        VStack(alignment: .leading, spacing: 8) {
                            Text(step.text).font(.callout)
                            if let data = step.frameImageData, let image = UIImage(data: data) {
                                Image(uiImage: image)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 160)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }
                    }
                }
            }
        } else if recipe.extractionStatus == .processing {
            ProgressView("Working on the steps…")
                .frame(maxWidth: .infinity, alignment: .center)
                .padding()
        }
    }

    @ViewBuilder
    private var sourceFooter: some View {
        if let url = recipe.sourceURL {
            Link(destination: url) {
                Label("Open original reel", systemImage: "arrow.up.right.square")
            }
            .font(.callout)
            .padding(.top, 8)
        }
    }

    private func addAllToShoppingList() {
        let factor = scaleFactor
        for ingredient in recipe.ingredientList {
            let scaledQuantity = ingredient.quantity.map { $0 * factor }
            let item = ShoppingListItem(
                name: ingredient.name,
                quantity: scaledQuantity,
                unit: ingredient.unit,
                note: ingredient.note,
                sourceRecipe: recipe
            )
            context.insert(item)
        }
        try? context.save()
        showShoppingConfirmation = true
    }
}

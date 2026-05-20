import SwiftUI
import SwiftData

struct FavoritesView: View {
    @Query(filter: #Predicate<Recipe> { $0.isFavorite == true },
           sort: \Recipe.updatedAt, order: .reverse) private var favorites: [Recipe]

    var body: some View {
        Group {
            if favorites.isEmpty {
                EmptyStateView(
                    systemImage: "heart",
                    title: "No favorites yet",
                    message: "Tap the heart on any recipe to keep it here."
                )
            } else {
                List(favorites) { recipe in
                    NavigationLink(value: recipe) {
                        FavoriteRow(recipe: recipe)
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Favorites")
        .navigationDestination(for: Recipe.self) { RecipeDetailView(recipe: $0) }
    }
}

private struct FavoriteRow: View {
    let recipe: Recipe
    var body: some View {
        HStack(spacing: 12) {
            ThumbnailView(data: recipe.thumbnailData, size: 56)
            VStack(alignment: .leading, spacing: 4) {
                Text(recipe.title).font(.headline)
                HStack {
                    Label("\(recipe.totalMinutes)m", systemImage: "clock")
                    Text("•")
                    Text(recipe.mealType.displayName)
                }
                .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

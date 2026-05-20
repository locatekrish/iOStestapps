import SwiftUI
import SwiftData

struct RecipeListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Recipe.createdAt, order: .reverse) private var allRecipes: [Recipe]

    @State private var searchText = ""
    @State private var sort: RecipeSort = .recentlyAdded
    @State private var showFilters = false
    @State private var filters = RecipeFilters()

    var body: some View {
        Group {
            if allRecipes.isEmpty {
                EmptyStateView(
                    systemImage: "fork.knife.circle",
                    title: "No recipes yet",
                    message: "Share a cooking reel from Instagram or paste a link in the Import tab to get started."
                )
            } else if displayedRecipes.isEmpty {
                EmptyStateView(
                    systemImage: "magnifyingglass",
                    title: "No matches",
                    message: "Try adjusting your search or filters."
                )
            } else {
                List {
                    ForEach(displayedRecipes) { recipe in
                        NavigationLink(value: recipe) {
                            RecipeRow(recipe: recipe)
                        }
                    }
                    .onDelete(perform: delete)
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Recipes")
        .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search recipes & ingredients")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("Sort", selection: $sort) {
                        ForEach(RecipeSort.allCases) { sort in
                            Text(sort.displayName).tag(sort)
                        }
                    }
                    Button { showFilters = true } label: {
                        Label("Filters\(filters.activeCount > 0 ? " (\(filters.activeCount))" : "")", systemImage: "line.3.horizontal.decrease.circle")
                    }
                    if filters.activeCount > 0 {
                        Button(role: .destructive) { filters = RecipeFilters() } label: {
                            Label("Clear filters", systemImage: "xmark.circle")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .navigationDestination(for: Recipe.self) { RecipeDetailView(recipe: $0) }
        .sheet(isPresented: $showFilters) { FiltersSheet(filters: $filters) }
    }

    private var displayedRecipes: [Recipe] {
        var result = allRecipes

        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !query.isEmpty {
            result = result.filter { recipe in
                if recipe.title.lowercased().contains(query) { return true }
                if recipe.summary.lowercased().contains(query) { return true }
                if recipe.ingredientList.contains(where: { $0.name.lowercased().contains(query) }) { return true }
                return false
            }
        }

        result = filters.apply(to: result)

        switch sort {
        case .recentlyAdded:  result.sort { $0.createdAt > $1.createdAt }
        case .alphabetical:   result.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        case .totalTime:      result.sort { $0.totalMinutes < $1.totalMinutes }
        case .favoritesFirst: result.sort { ($0.isFavorite ? 1 : 0) > ($1.isFavorite ? 1 : 0) }
        }
        return result
    }

    private func delete(at offsets: IndexSet) {
        let snapshot = displayedRecipes
        for index in offsets.sorted(by: >) {
            context.delete(snapshot[index])
        }
        try? context.save()
    }
}

private struct RecipeRow: View {
    let recipe: Recipe

    var body: some View {
        HStack(spacing: 12) {
            ThumbnailView(data: recipe.thumbnailData, size: 64)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(recipe.title)
                        .font(.headline)
                        .lineLimit(2)
                    if recipe.isFavorite {
                        Image(systemName: "heart.fill")
                            .foregroundStyle(.pink)
                            .font(.caption)
                    }
                }
                HStack(spacing: 8) {
                    Label("\(recipe.totalMinutes)m", systemImage: "clock")
                    Text("•")
                    Text(recipe.cuisine.displayName)
                    if recipe.extractionStatus == .processing {
                        Text("•")
                        Text("Processing…").foregroundStyle(.orange)
                    } else if recipe.extractionStatus == .failed {
                        Text("•")
                        Text("Failed").foregroundStyle(.red)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

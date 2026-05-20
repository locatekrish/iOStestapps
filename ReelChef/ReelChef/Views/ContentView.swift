import SwiftUI

struct ContentView: View {
    @Environment(ImportCoordinator.self) private var importer

    var body: some View {
        TabView {
            NavigationStack { RecipeListView() }
                .tabItem { Label("Recipes", systemImage: "book.closed") }

            NavigationStack { ImportReelView() }
                .tabItem { Label("Import", systemImage: "square.and.arrow.down") }

            NavigationStack { FavoritesView() }
                .tabItem { Label("Favorites", systemImage: "heart") }

            NavigationStack { MealPlanView() }
                .tabItem { Label("Meal Plan", systemImage: "calendar") }

            NavigationStack { ShoppingListView() }
                .tabItem { Label("Shopping", systemImage: "cart") }
        }
        .overlay(alignment: .top) {
            if !importer.activeImports.isEmpty {
                ImportProgressBanner()
                    .padding(.horizontal)
                    .padding(.top, 4)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.easeInOut, value: importer.activeImports.count)
    }
}

private struct ImportProgressBanner: View {
    @Environment(ImportCoordinator.self) private var importer

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(importer.activeImports) { item in
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Importing \(item.displayName)")
                            .font(.caption.weight(.semibold))
                        Text(item.stage.rawValue)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
            }
        }
        .padding(10)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }
}

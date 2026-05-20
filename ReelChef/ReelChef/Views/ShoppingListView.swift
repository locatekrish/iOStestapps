import SwiftUI
import SwiftData

struct ShoppingListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \ShoppingListItem.addedAt, order: .reverse) private var items: [ShoppingListItem]

    @State private var newItemName: String = ""

    var body: some View {
        Group {
            if items.isEmpty {
                EmptyStateView(
                    systemImage: "cart",
                    title: "Shopping list is empty",
                    message: "Open a recipe and tap “Add all to shopping list”, or jot something down below."
                )
            } else {
                List {
                    Section {
                        ForEach(unchecked) { item in
                            row(for: item)
                        }
                        .onDelete { offsets in delete(offsets, in: unchecked) }
                    } header: {
                        Text("To buy")
                    }
                    if !checked.isEmpty {
                        Section {
                            ForEach(checked) { item in
                                row(for: item)
                            }
                            .onDelete { offsets in delete(offsets, in: checked) }
                        } header: {
                            HStack {
                                Text("Done")
                                Spacer()
                                Button("Clear done", role: .destructive) {
                                    for item in checked { context.delete(item) }
                                    try? context.save()
                                }
                                .font(.caption)
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Shopping")
        .safeAreaInset(edge: .bottom) { quickAddBar }
    }

    private var unchecked: [ShoppingListItem] { items.filter { !$0.isChecked } }
    private var checked: [ShoppingListItem] { items.filter { $0.isChecked } }

    private func row(for item: ShoppingListItem) -> some View {
        Button {
            item.isChecked.toggle()
            try? context.save()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: item.isChecked ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(item.isChecked ? Color.accentColor : .secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.displayLine)
                        .strikethrough(item.isChecked)
                        .foregroundStyle(item.isChecked ? .secondary : .primary)
                    if let recipe = item.sourceRecipe {
                        Text(recipe.title).font(.caption2).foregroundStyle(.tertiary)
                    }
                }
                Spacer()
            }
        }
        .buttonStyle(.plain)
    }

    private var quickAddBar: some View {
        HStack {
            TextField("Add an item…", text: $newItemName)
                .textFieldStyle(.roundedBorder)
                .submitLabel(.done)
                .onSubmit(addNewItem)
            Button(action: addNewItem) {
                Image(systemName: "plus.circle.fill")
                    .font(.title2)
            }
            .disabled(newItemName.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(.horizontal).padding(.vertical, 8)
        .background(.regularMaterial)
    }

    private func addNewItem() {
        let trimmed = newItemName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let parsed = IngredientNormalizer.parse(trimmed)
        let item = ShoppingListItem(
            name: parsed?.name ?? trimmed,
            quantity: parsed?.quantity,
            unit: parsed?.unit,
            note: parsed?.note
        )
        context.insert(item)
        try? context.save()
        newItemName = ""
    }

    private func delete(_ offsets: IndexSet, in source: [ShoppingListItem]) {
        for index in offsets.sorted(by: >) { context.delete(source[index]) }
        try? context.save()
    }
}

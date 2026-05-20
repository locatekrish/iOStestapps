import SwiftUI
import SwiftData

struct ImportReelView: View {
    @Environment(ImportCoordinator.self) private var importer
    @Environment(\.modelContext) private var context

    @State private var urlString: String = ""
    @State private var caption: String = ""

    var body: some View {
        Form {
            Section {
                TextField("https://www.instagram.com/reel/…", text: $urlString, axis: .vertical)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.URL)
                    .autocorrectionDisabled()
                    .lineLimit(2...4)

                TextField("Optional: paste the reel's caption here", text: $caption, axis: .vertical)
                    .lineLimit(3...10)
                    .textInputAutocapitalization(.sentences)
            } header: {
                Text("Import from URL")
            } footer: {
                Text("Tip: pasting the caption alongside the URL gives the best results, since Instagram doesn't always expose it to outside apps.")
            }

            Section {
                Button {
                    Task {
                        await importer.importReel(urlString: urlString, caption: caption)
                        urlString = ""
                        caption = ""
                    }
                } label: {
                    Label("Import Reel", systemImage: "square.and.arrow.down")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(urlString.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            Section("How it works") {
                Label("Share a reel from Instagram → choose Save to ReelChef.",
                      systemImage: "square.and.arrow.up")
                Label("Or paste the reel URL above and tap Import.",
                      systemImage: "link")
                Label("ReelChef extracts ingredients & steps on-device using your video, audio, and caption text.",
                      systemImage: "wand.and.stars")
                Label("Recipes sync across your devices via iCloud.",
                      systemImage: "icloud")
            }
        }
        .navigationTitle("Import")
    }
}

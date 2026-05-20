import UIKit
import Social
import UniformTypeIdentifiers

/// Receives an Instagram reel from the system share sheet, pulls out the
/// shared URL (and any caption text Instagram included), and hands it to
/// the main app via two channels:
///   1. App Group file queue (`PendingImportStore`) — survives if the main app
///      isn't running.
///   2. `reelchef://` deep link — wakes the app immediately if it can.
class ShareViewController: SLComposeServiceViewController {

    private var detectedURL: URL?
    private var detectedText: String = ""

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Save to ReelChef"
        placeholder = "Add a note (optional)"
        loadSharedAttachments()
    }

    override func isContentValid() -> Bool {
        detectedURL != nil
    }

    override func didSelectPost() {
        guard let url = detectedURL else {
            extensionContext?.completeRequest(returningItems: [], completionHandler: nil)
            return
        }
        let caption = combine(text: detectedText, note: contentText ?? "")
        let item = PendingImport(urlString: url.absoluteString, captionText: caption)

        Task {
            try? await PendingImportStore.shared.enqueue(item)
            await MainActor.run {
                openHostApp(item: item)
                self.extensionContext?.completeRequest(returningItems: [], completionHandler: nil)
            }
        }
    }

    override func configurationItems() -> [Any]! { [] }

    private func loadSharedAttachments() {
        guard let items = extensionContext?.inputItems as? [NSExtensionItem] else { return }
        let group = DispatchGroup()

        for item in items {
            if let attributedTitle = item.attributedContentText?.string, !attributedTitle.isEmpty {
                detectedText = attributedTitle
            }
            for provider in item.attachments ?? [] {
                if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                    group.enter()
                    provider.loadItem(forTypeIdentifier: UTType.url.identifier, options: nil) { value, _ in
                        if let url = value as? URL { self.detectedURL = url }
                        group.leave()
                    }
                } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                    group.enter()
                    provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { value, _ in
                        if let text = value as? String {
                            if self.detectedText.isEmpty { self.detectedText = text }
                            if self.detectedURL == nil, let url = self.firstURL(in: text) {
                                self.detectedURL = url
                            }
                        }
                        group.leave()
                    }
                }
            }
        }
        group.notify(queue: .main) { [weak self] in
            self?.validateContent()
        }
    }

    private func firstURL(in text: String) -> URL? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return nil }
        let range = NSRange(location: 0, length: (text as NSString).length)
        return detector.firstMatch(in: text, range: range)?.url
    }

    private func combine(text: String, note: String) -> String {
        let parts = [text, note].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return parts.joined(separator: "\n\n")
    }

    private func openHostApp(item: PendingImport) {
        var components = URLComponents()
        components.scheme = "reelchef"
        components.host = "import"
        components.queryItems = [
            URLQueryItem(name: "url", value: item.urlString),
            URLQueryItem(name: "caption", value: item.captionText),
        ]
        guard let url = components.url else { return }

        // Reach back to the host app via the responder chain (private API on
        // UIApplication is off-limits in app extensions; this walks responders
        // for an `openURL:` selector, which is the canonical workaround).
        var responder: UIResponder? = self
        while let r = responder {
            if r.responds(to: NSSelectorFromString("openURL:")) {
                _ = r.perform(NSSelectorFromString("openURL:"), with: url)
                return
            }
            responder = r.next
        }
    }
}

import Foundation

/// Best-effort fetcher for public Instagram reel metadata.
///
/// Strategy: GET the public reel URL with a regular user-agent and parse
/// OpenGraph meta tags. This works for many public reels but Instagram
/// can change their HTML or require login at any time. If you need
/// reliable ingestion in production, route through an authenticated API
/// or a paid third-party fetcher.
actor InstagramReelFetcher {

    struct FetchedReel {
        var pageURL: URL
        var videoURL: URL?
        var thumbnailURL: URL?
        var caption: String
    }

    enum FetchError: LocalizedError {
        case invalidURL
        case requestFailed(Int)
        case parseFailed

        var errorDescription: String? {
            switch self {
            case .invalidURL:           return "That doesn't look like a valid Instagram URL."
            case .requestFailed(let s): return "Instagram returned status \(s). The post may be private or removed."
            case .parseFailed:          return "Couldn't read metadata from the reel page."
            }
        }
    }

    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func fetch(from input: String) async throws -> FetchedReel {
        guard let url = canonicalize(input) else { throw FetchError.invalidURL }

        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue(
            "Mozilla/5.0 (iPhone; CPU iPhone OS 17_4 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Mobile/15E148 Safari/604.1",
            forHTTPHeaderField: "User-Agent"
        )
        request.setValue("en-US,en;q=0.9", forHTTPHeaderField: "Accept-Language")

        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw FetchError.requestFailed(http.statusCode)
        }
        guard let html = String(data: data, encoding: .utf8) else { throw FetchError.parseFailed }

        let videoURL = openGraphValue(in: html, property: "og:video")
            ?? openGraphValue(in: html, property: "og:video:secure_url")
        let thumbnailURL = openGraphValue(in: html, property: "og:image")
        let caption = openGraphValue(in: html, property: "og:description")
            ?? openGraphValue(in: html, property: "og:title")
            ?? ""

        return FetchedReel(
            pageURL: url,
            videoURL: videoURL.flatMap(URL.init(string:)),
            thumbnailURL: thumbnailURL.flatMap(URL.init(string:)),
            caption: htmlDecoded(caption)
        )
    }

    private func canonicalize(_ input: String) -> URL? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed) else { return nil }
        guard let host = url.host?.lowercased(), host.contains("instagram.com") else { return nil }
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        components?.queryItems = nil
        components?.fragment = nil
        return components?.url
    }

    private func openGraphValue(in html: String, property: String) -> String? {
        let pattern = #"<meta\s+(?:[^>]*?\s+)?(?:property|name)=["']\#(property)["'][^>]*?content=["']([^"']*)["']"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let range = NSRange(html.startIndex..<html.endIndex, in: html)
        guard let match = regex.firstMatch(in: html, options: [], range: range), match.numberOfRanges >= 2,
              let valueRange = Range(match.range(at: 1), in: html) else {
            return nil
        }
        return String(html[valueRange])
    }

    private func htmlDecoded(_ string: String) -> String {
        var s = string
        let entities: [(String, String)] = [
            ("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"),
            ("&quot;", "\""), ("&#39;", "'"), ("&apos;", "'"),
            ("&nbsp;", " "), ("&#10;", "\n"), ("&#x2F;", "/"),
        ]
        for (entity, replacement) in entities {
            s = s.replacingOccurrences(of: entity, with: replacement)
        }
        // Numeric entities like &#1234;
        let pattern = "&#(\\d+);"
        if let regex = try? NSRegularExpression(pattern: pattern) {
            let nsr = NSRange(s.startIndex..<s.endIndex, in: s)
            let matches = regex.matches(in: s, range: nsr).reversed()
            for m in matches {
                if let codeRange = Range(m.range(at: 1), in: s),
                   let entityRange = Range(m.range, in: s),
                   let code = UInt32(s[codeRange]),
                   let scalar = Unicode.Scalar(code) {
                    s.replaceSubrange(entityRange, with: String(Character(scalar)))
                }
            }
        }
        return s
    }

    /// Downloads the reel's MP4 to a temporary file. Returns nil on any
    /// failure so the orchestrator can still build a recipe from the caption.
    func downloadVideo(from url: URL) async -> URL? {
        var request = URLRequest(url: url)
        request.timeoutInterval = 60
        request.setValue("video/mp4,video/*;q=0.9,*/*;q=0.8", forHTTPHeaderField: "Accept")
        do {
            let (tempURL, _) = try await session.download(for: request)
            let dest = FileManager.default.temporaryDirectory
                .appendingPathComponent("reel-\(UUID().uuidString).mp4")
            try FileManager.default.moveItem(at: tempURL, to: dest)
            return dest
        } catch {
            return nil
        }
    }
}

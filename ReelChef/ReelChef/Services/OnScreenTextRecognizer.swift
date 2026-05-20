import Foundation
import Vision
import UIKit

/// Runs Vision text recognition over sampled video frames. Cooking reels
/// often overlay ingredient lists on-screen, and this is the cheapest way
/// to capture them without an LLM.
struct OnScreenTextRecognizer {

    func recognizeText(in frames: [VideoFrameSampler.Frame]) async -> String {
        guard !frames.isEmpty else { return "" }
        var seen: Set<String> = []
        var lines: [String] = []

        for frame in frames {
            let recognized = await recognize(image: frame.image)
            for line in recognized {
                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                guard trimmed.count >= 3 else { continue }
                let key = trimmed.lowercased()
                if seen.contains(key) { continue }
                seen.insert(key)
                lines.append(trimmed)
            }
        }
        return lines.joined(separator: "\n")
    }

    private func recognize(image: UIImage) async -> [String] {
        guard let cgImage = image.cgImage else { return [] }
        return await withCheckedContinuation { continuation in
            var didResume = false
            let resumeOnce: ([String]) -> Void = { value in
                guard !didResume else { return }
                didResume = true
                continuation.resume(returning: value)
            }
            let request = VNRecognizeTextRequest { request, _ in
                let observations = (request.results as? [VNRecognizedTextObservation]) ?? []
                resumeOnce(observations.compactMap { $0.topCandidates(1).first?.string })
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.recognitionLanguages = ["en-US"]
            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up)
            do {
                try handler.perform([request])
            } catch {
                resumeOnce([])
            }
        }
    }
}

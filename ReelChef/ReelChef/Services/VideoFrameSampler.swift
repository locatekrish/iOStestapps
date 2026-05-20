import AVFoundation
import UIKit

/// Pulls evenly spaced frames out of a video file. Used both for step
/// thumbnails (visual reference) and for downstream on-screen text OCR.
struct VideoFrameSampler {

    struct Frame {
        var image: UIImage
        var timestampSeconds: Double
    }

    var intervalSeconds: Double = 1.5
    var maximumFrames: Int = 16
    var maxDimension: CGFloat = 720

    func sampleFrames(from videoURL: URL) async throws -> [Frame] {
        let asset = AVURLAsset(url: videoURL)
        let duration = try await asset.load(.duration).seconds
        guard duration.isFinite, duration > 0 else { return [] }

        let count = min(maximumFrames, max(1, Int(duration / intervalSeconds)))
        let stride = duration / Double(count)
        let times = (0..<count).map { i -> CMTime in
            let seconds = stride * Double(i) + (stride / 2)
            return CMTime(seconds: seconds, preferredTimescale: 600)
        }

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .init(value: 1, timescale: 4)
        generator.requestedTimeToleranceAfter = .init(value: 1, timescale: 4)
        generator.maximumSize = CGSize(width: maxDimension, height: maxDimension)

        var frames: [Frame] = []
        for time in times {
            do {
                let result = try await generator.image(at: time)
                let image = UIImage(cgImage: result.image)
                frames.append(Frame(image: image, timestampSeconds: result.actualTime.seconds))
            } catch {
                continue
            }
        }
        return frames
    }

    func thumbnail(from videoURL: URL) async -> UIImage? {
        let asset = AVURLAsset(url: videoURL)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 720, height: 720)
        let midpoint = (try? await asset.load(.duration).seconds).map { $0 / 2 } ?? 1
        let time = CMTime(seconds: midpoint, preferredTimescale: 600)
        return try? await UIImage(cgImage: generator.image(at: time).image)
    }
}

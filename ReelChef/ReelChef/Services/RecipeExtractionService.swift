import Foundation
import SwiftData
import UIKit

/// Top-level orchestrator: takes a reel URL (or URL + pre-supplied caption
/// from the Share Extension) and produces a saved `Recipe` in the SwiftData
/// store. All stages are best-effort; if a stage fails, we still try to
/// produce a recipe from whatever data we have.
@MainActor
final class RecipeExtractionService {

    enum Stage: String {
        case fetchingMetadata = "Reading reel metadata"
        case downloadingVideo = "Downloading video"
        case samplingFrames   = "Sampling video frames"
        case transcribing     = "Transcribing audio"
        case recognizingText  = "Reading on-screen text"
        case parsing          = "Parsing recipe"
        case saving           = "Saving"
    }

    private let fetcher = InstagramReelFetcher()
    private let frameSampler = VideoFrameSampler()
    private let transcriber = AudioTranscriber()
    private let textRecognizer = OnScreenTextRecognizer()
    private let parser = RecipeTextParser()

    /// Insert a placeholder recipe immediately so the UI can show progress,
    /// then fill it in as stages complete.
    func ingest(
        sourceURL: URL?,
        preSuppliedCaption: String,
        in context: ModelContext,
        progress: ((Stage) -> Void)? = nil
    ) async -> Recipe {
        let recipe = Recipe(
            title: "Importing reel…",
            sourceURLString: sourceURL?.absoluteString,
            captionText: preSuppliedCaption,
            extractionStatus: .processing
        )
        context.insert(recipe)
        try? context.save()

        do {
            progress?(.fetchingMetadata)
            var caption = preSuppliedCaption
            var videoURL: URL?
            var thumbnailURLString: String?

            if let sourceURL {
                let fetched = try? await fetcher.fetch(from: sourceURL.absoluteString)
                if let fetched {
                    if !fetched.caption.isEmpty {
                        caption = caption.isEmpty ? fetched.caption : caption + "\n\n" + fetched.caption
                    }
                    videoURL = fetched.videoURL
                    thumbnailURLString = fetched.thumbnailURL?.absoluteString
                }
            }

            var transcript = ""
            var onScreenText = ""
            var stepFrames: [VideoFrameSampler.Frame] = []
            var thumbnailData: Data?

            if let videoURL {
                progress?(.downloadingVideo)
                if let downloaded = await fetcher.downloadVideo(from: videoURL) {
                    defer { try? FileManager.default.removeItem(at: downloaded) }

                    progress?(.samplingFrames)
                    stepFrames = (try? await frameSampler.sampleFrames(from: downloaded)) ?? []
                    if let thumb = await frameSampler.thumbnail(from: downloaded) {
                        thumbnailData = thumb.jpegData(compressionQuality: 0.7)
                    }

                    progress?(.recognizingText)
                    onScreenText = await textRecognizer.recognizeText(in: stepFrames)

                    progress?(.transcribing)
                    transcript = await transcriber.transcribe(videoURL: downloaded)
                }
            }

            if thumbnailData == nil, let urlString = thumbnailURLString, let url = URL(string: urlString),
               let data = try? await URLSession.shared.data(from: url).0,
               let image = UIImage(data: data) {
                thumbnailData = image.jpegData(compressionQuality: 0.7)
            }

            progress?(.parsing)
            let parsed = parser.parse(
                caption: caption,
                transcript: transcript,
                onScreenText: onScreenText
            )

            progress?(.saving)
            apply(parsed: parsed, to: recipe, in: context)
            recipe.captionText = caption
            recipe.transcript = transcript
            recipe.onScreenText = onScreenText
            recipe.sourceThumbnailURLString = thumbnailURLString
            recipe.thumbnailData = thumbnailData
            recipe.extractionStatus = .completed
            recipe.updatedAt = .now

            attachFrames(stepFrames, to: recipe)
            try context.save()
        } catch {
            recipe.extractionStatus = .failed
            recipe.extractionError = error.localizedDescription
            try? context.save()
        }
        return recipe
    }

    private func apply(parsed: RecipeTextParser.Result, to recipe: Recipe, in context: ModelContext) {
        recipe.title = parsed.title.isEmpty ? "Untitled Recipe" : parsed.title
        recipe.summary = parsed.summary
        recipe.difficulty = parsed.difficulty
        recipe.cuisine = parsed.cuisine
        recipe.mealType = parsed.mealType
        recipe.dietaryTags = parsed.dietaryTags
        recipe.prepMinutes = parsed.prepMinutes
        recipe.cookMinutes = parsed.cookMinutes
        recipe.servings = parsed.servings

        for ingredient in parsed.ingredients {
            ingredient.recipe = recipe
            context.insert(ingredient)
        }
        for step in parsed.steps {
            step.recipe = recipe
            context.insert(step)
        }
    }

    private func attachFrames(_ frames: [VideoFrameSampler.Frame], to recipe: Recipe) {
        let steps = recipe.stepList.sorted { $0.order < $1.order }
        guard !frames.isEmpty, !steps.isEmpty else { return }
        for (index, step) in steps.enumerated() {
            let frameIndex = min(index, frames.count - 1)
            let frame = frames[frameIndex]
            step.frameImageData = frame.image.jpegData(compressionQuality: 0.6)
            step.timestampSeconds = frame.timestampSeconds
        }
    }
}

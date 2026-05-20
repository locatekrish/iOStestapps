import Foundation
import AVFoundation
import Speech

/// Transcribes a video file's audio track using Apple's on-device Speech
/// framework. Requires `NSSpeechRecognitionUsageDescription` and
/// `NSMicrophoneUsageDescription` in Info.plist (already set in project.yml).
///
/// Returns an empty string on permission denial or any failure so the
/// extraction pipeline can still produce a recipe from the caption alone.
struct AudioTranscriber {

    func transcribe(videoURL: URL) async -> String {
        guard await requestAuthorization() else { return "" }

        let audioURL = await extractAudioTrack(from: videoURL)
        guard let audioURL else { return "" }
        defer { try? FileManager.default.removeItem(at: audioURL) }

        guard let recognizer = SFSpeechRecognizer(), recognizer.isAvailable else { return "" }
        recognizer.defaultTaskHint = .dictation
        recognizer.supportsOnDeviceRecognition = true

        let request = SFSpeechURLRecognitionRequest(url: audioURL)
        request.shouldReportPartialResults = false
        request.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition

        return await withCheckedContinuation { continuation in
            var didResume = false
            let resume: (String) -> Void = { value in
                guard !didResume else { return }
                didResume = true
                continuation.resume(returning: value)
            }
            let task = recognizer.recognitionTask(with: request) { result, error in
                if let error {
                    if (error as NSError).code != 203 { /* not "no speech" — ignore */ }
                    resume(result?.bestTranscription.formattedString ?? "")
                    return
                }
                guard let result else { return }
                if result.isFinal { resume(result.bestTranscription.formattedString) }
            }
            _ = task
        }
    }

    private func requestAuthorization() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    private func extractAudioTrack(from videoURL: URL) async -> URL? {
        let asset = AVURLAsset(url: videoURL)
        let audioTracks = (try? await asset.loadTracks(withMediaType: .audio)) ?? []
        guard !audioTracks.isEmpty else { return nil }

        guard let exporter = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else { return nil }
        let outURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("reel-audio-\(UUID().uuidString).m4a")
        exporter.outputURL = outURL
        exporter.outputFileType = .m4a

        return await withCheckedContinuation { continuation in
            exporter.exportAsynchronously {
                if exporter.status == .completed {
                    continuation.resume(returning: outURL)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }
}

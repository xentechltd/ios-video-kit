import Foundation

/// Combines AVFoundation export progress with fallbacks for the long "waiting" phase.
///
/// `AVAssetExportSession.progress` often stays at 0 while the session prepares (especially with
/// video compositions), then jumps to 1 near the end. Output file size and elapsed time provide
/// smoother feedback until AVFoundation starts reporting real progress.
enum ConversionProgressEstimator {
    static func estimate(
        exportProgress: Float,
        outputURL: URL,
        inputFileSize: Int64,
        durationSeconds: Double,
        elapsedSeconds: TimeInterval
    ) -> Float {
        let avProgress = min(max(exportProgress, 0), 1)
        if avProgress > 0.01 {
            return avProgress
        }

        let fileProgress = fileSizeProgress(outputURL: outputURL, inputFileSize: inputFileSize)
        let timeProgress = timeBasedProgress(durationSeconds: durationSeconds, elapsedSeconds: elapsedSeconds)

        // Prefer whichever fallback is furthest along once AVFoundation is still at 0.
        return min(max(fileProgress, timeProgress), 0.99)
    }

    private static func fileSizeProgress(outputURL: URL, inputFileSize: Int64) -> Float {
        guard inputFileSize > 0,
              let outputSize = try? outputURL.resourceValues(forKeys: [.fileSizeKey]).fileSize,
              outputSize > 0 else {
            return 0
        }

        // Transcoded output size varies; input size is a rough upper bound for movement.
        return min(Float(outputSize) / Float(inputFileSize), 0.99)
    }

    private static func timeBasedProgress(durationSeconds: Double, elapsedSeconds: TimeInterval) -> Float {
        // Rough heuristic: export often takes around 0.5–1.5x realtime depending on preset/device.
        let estimatedSeconds = max(durationSeconds * 1.0 + 1.0, 2.0)
        return Float(min(elapsedSeconds / estimatedSeconds, 0.99))
    }
}

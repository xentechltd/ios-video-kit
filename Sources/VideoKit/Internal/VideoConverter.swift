import AVFoundation
import Foundation

enum VideoConverter {
    static func convert(
        inputURL: URL,
        outputPath: String,
        config: ConversionConfig,
        onProgress: @escaping @Sendable (Float) -> Void
    ) async throws {
        let outputURL = URL(fileURLWithPath: outputPath)
        try? FileManager.default.removeItem(at: outputURL)

        let frameRate = config.frameRate
        let resolutionPreset = config.resolutionPreset
        let outputFormat = config.outputFormat
        let rotateToPortrait = config.rotateToPortrait

        let asset = AVURLAsset(url: inputURL)
        guard let videoTrack = try await asset.loadTracks(withMediaType: .video).first else {
            throw VideoKitError.noVideoTrack
        }

        let currentFrameRate = videoTrack.nominalFrameRate
        let naturalSize = try await videoTrack.load(.naturalSize)
        let preferredTransform = try await videoTrack.load(.preferredTransform)

        let targetFrameRate = frameRate ?? Double(currentFrameRate)
        let needsFrameRateConversion = abs(currentFrameRate - Float(targetFrameRate)) > 0.5
        let needsComposition = needsFrameRateConversion || rotateToPortrait

        let exportSession: AVAssetExportSession

        if needsComposition {
            let composition = AVMutableComposition()
            guard let compositionVideoTrack = composition.addMutableTrack(
                withMediaType: .video,
                preferredTrackID: kCMPersistentTrackID_Invalid
            ) else {
                throw VideoKitError.compositionTrackCreationFailed
            }

            let audioTrack = try await asset.loadTracks(withMediaType: .audio).first
            var compositionAudioTrack: AVMutableCompositionTrack?
            if let audioTrack {
                compositionAudioTrack = composition.addMutableTrack(
                    withMediaType: .audio,
                    preferredTrackID: kCMPersistentTrackID_Invalid
                )
            }

            let duration = try await asset.load(.duration)

            try compositionVideoTrack.insertTimeRange(
                CMTimeRange(start: .zero, duration: duration),
                of: videoTrack,
                at: .zero
            )

            if let audioTrack, let compositionAudioTrack {
                try compositionAudioTrack.insertTimeRange(
                    CMTimeRange(start: .zero, duration: duration),
                    of: audioTrack,
                    at: .zero
                )
            }

            let videoComposition = AVMutableVideoComposition()

            if needsFrameRateConversion {
                videoComposition.frameDuration = CMTime(value: 1, timescale: Int32(targetFrameRate))
            } else {
                videoComposition.frameDuration = CMTime(value: 1, timescale: Int32(currentFrameRate))
            }

            compositionVideoTrack.preferredTransform = .identity

            let pixelTransform: CGAffineTransform
            let renderSize: CGSize

            if rotateToPortrait {
                let rotationResult = calculateRotationTransform(
                    naturalSize: naturalSize,
                    preferredTransform: preferredTransform
                )
                pixelTransform = rotationResult.pixelTransform
                renderSize = rotationResult.renderSize
            } else {
                pixelTransform = preferredTransform
                let transformedSize = naturalSize.applying(preferredTransform)
                renderSize = applyResolutionPreset(
                    size: CGSize(width: abs(transformedSize.width), height: abs(transformedSize.height)),
                    preset: resolutionPreset
                )
                compositionVideoTrack.preferredTransform = preferredTransform
            }

            videoComposition.renderSize = renderSize

            let instruction = AVMutableVideoCompositionInstruction()
            instruction.timeRange = CMTimeRange(start: .zero, duration: duration)

            let layerInstruction = AVMutableVideoCompositionLayerInstruction(assetTrack: compositionVideoTrack)
            layerInstruction.setTransform(pixelTransform, at: .zero)

            instruction.layerInstructions = [layerInstruction]
            videoComposition.instructions = [instruction]

            let preset = getExportPreset(resolutionPreset: resolutionPreset, renderSize: renderSize)
            guard let session = AVAssetExportSession(asset: composition, presetName: preset) else {
                throw VideoKitError.exportSessionCreationFailed
            }

            session.outputURL = outputURL
            session.outputFileType = getOutputFileType(outputFormat: outputFormat)
            session.shouldOptimizeForNetworkUse = false
            session.videoComposition = videoComposition

            exportSession = session
        } else {
            let transformedSize = naturalSize.applying(preferredTransform)
            let targetSize = applyResolutionPreset(
                size: CGSize(width: abs(transformedSize.width), height: abs(transformedSize.height)),
                preset: resolutionPreset
            )

            let preset = getExportPreset(resolutionPreset: resolutionPreset, renderSize: targetSize)
            guard let session = AVAssetExportSession(asset: asset, presetName: preset) else {
                throw VideoKitError.exportSessionCreationFailed
            }

            session.outputURL = outputURL
            session.outputFileType = getOutputFileType(outputFormat: outputFormat)
            session.shouldOptimizeForNetworkUse = false
            exportSession = session
        }

        let durationSeconds = max(CMTimeGetSeconds(try await asset.load(.duration)), 0)
        let inputFileSize = (try? inputURL.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
        let exportStart = Date()

        let progressTimer = Timer(timeInterval: 0.1, repeats: true) { [weak exportSession] timer in
            guard let exportSession else {
                timer.invalidate()
                return
            }

            switch exportSession.status {
            case .waiting, .exporting:
                let progress = ConversionProgressEstimator.estimate(
                    exportProgress: exportSession.progress,
                    outputURL: outputURL,
                    inputFileSize: inputFileSize,
                    durationSeconds: durationSeconds,
                    elapsedSeconds: Date().timeIntervalSince(exportStart)
                )
                onProgress(progress)
            default:
                timer.invalidate()
            }
        }
        RunLoop.main.add(progressTimer, forMode: .common)

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            exportSession.exportAsynchronously {
                progressTimer.invalidate()
                switch exportSession.status {
                case .completed:
                    continuation.resume()
                case .failed:
                    continuation.resume(throwing: exportSession.error ?? VideoKitError.conversionFailed(reason: "Export failed"))
                case .cancelled:
                    continuation.resume(throwing: VideoKitError.conversionFailed(reason: "Export cancelled"))
                default:
                    continuation.resume(throwing: VideoKitError.conversionFailed(reason: "Export failed with unknown error"))
                }
            }
        }

        await MainActor.run {
            onProgress(1)
        }
    }

    private static func calculateBoundingBox(rect: CGRect, transform: CGAffineTransform) -> CGRect {
        let corners = [
            CGPoint(x: rect.minX, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.maxY),
            CGPoint(x: rect.minX, y: rect.maxY),
        ]

        let transformedCorners = corners.map { $0.applying(transform) }

        let minX = transformedCorners.map(\.x).min() ?? 0
        let maxX = transformedCorners.map(\.x).max() ?? 0
        let minY = transformedCorners.map(\.y).min() ?? 0
        let maxY = transformedCorners.map(\.y).max() ?? 0

        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    private static func calculateRotationTransform(
        naturalSize: CGSize,
        preferredTransform: CGAffineTransform
    ) -> (pixelTransform: CGAffineTransform, renderSize: CGSize) {
        let displayedSize = naturalSize.applying(preferredTransform)
        let displayedWidth = abs(displayedSize.width)
        let displayedHeight = abs(displayedSize.height)

        let isCurrentlyPortrait = displayedHeight > displayedWidth

        if isCurrentlyPortrait {
            let naturalWidth = naturalSize.width
            let naturalHeight = naturalSize.height

            let inverseTransform = preferredTransform.inverted()
            let finalSize = naturalSize.applying(inverseTransform)
            let finalWidth = abs(finalSize.width)
            let finalHeight = abs(finalSize.height)

            let sourceCenterX = naturalWidth / 2
            let sourceCenterY = naturalHeight / 2

            let verticalFlip = CGAffineTransform(scaleX: 1.0, y: -1.0)
            let horizontalFlip = CGAffineTransform(scaleX: -1.0, y: 1.0)

            let transformWithoutTranslation = CGAffineTransform(translationX: -sourceCenterX, y: -sourceCenterY)
                .concatenating(inverseTransform)
                .concatenating(verticalFlip)
                .concatenating(horizontalFlip)

            let sourceRect = CGRect(x: 0, y: 0, width: naturalWidth, height: naturalHeight)
            let transformedBounds = calculateBoundingBox(rect: sourceRect, transform: transformWithoutTranslation)

            let destCenterX = finalWidth / 2
            let destCenterY = finalHeight / 2
            let transformedCenterX = transformedBounds.midX
            let transformedCenterY = transformedBounds.midY

            let offsetX = destCenterX - transformedCenterX
            let offsetY = destCenterY - transformedCenterY

            let pixelTransform = CGAffineTransform(
                a: transformWithoutTranslation.a,
                b: transformWithoutTranslation.b,
                c: transformWithoutTranslation.c,
                d: transformWithoutTranslation.d,
                tx: transformWithoutTranslation.tx + offsetX,
                ty: transformWithoutTranslation.ty + offsetY
            )

            return (pixelTransform, CGSize(width: finalWidth, height: finalHeight))
        } else {
            let naturalWidth = naturalSize.width
            let naturalHeight = naturalSize.height

            let isIdentity = preferredTransform.isIdentity

            let pixelTransform: CGAffineTransform

            let centerX = naturalWidth / 2
            let centerY = naturalHeight / 2

            if isIdentity {
                let transformWithoutTranslation = CGAffineTransform(translationX: -centerX, y: -centerY)
                    .rotated(by: .pi / 2)

                let sourceRect = CGRect(x: 0, y: 0, width: naturalWidth, height: naturalHeight)
                let transformedBounds = calculateBoundingBox(rect: sourceRect, transform: transformWithoutTranslation)

                let destRect = CGRect(x: 0, y: 0, width: naturalHeight, height: naturalWidth)
                let offsetX = destRect.midX - transformedBounds.midX
                let offsetY = destRect.midY - transformedBounds.midY

                pixelTransform = CGAffineTransform(
                    a: transformWithoutTranslation.a,
                    b: transformWithoutTranslation.b,
                    c: transformWithoutTranslation.c,
                    d: transformWithoutTranslation.d,
                    tx: transformWithoutTranslation.tx + offsetX,
                    ty: transformWithoutTranslation.ty + offsetY
                )
            } else {
                let inverseMetadata = preferredTransform.inverted()

                let baseTransform = CGAffineTransform(translationX: -centerX, y: -centerY)
                    .concatenating(inverseMetadata)
                    .rotated(by: .pi / 2)

                let verticalFlip = CGAffineTransform(scaleX: 1.0, y: -1.0)
                let horizontalFlip = CGAffineTransform(scaleX: -1.0, y: 1.0)

                let transformWithoutTranslation = baseTransform
                    .concatenating(verticalFlip)
                    .concatenating(horizontalFlip)

                let sourceRect = CGRect(x: 0, y: 0, width: naturalWidth, height: naturalHeight)
                let transformedBounds = calculateBoundingBox(rect: sourceRect, transform: transformWithoutTranslation)

                let destWidth = naturalHeight
                let destHeight = naturalWidth
                let destCenterX = destWidth / 2
                let destCenterY = destHeight / 2
                let transformedCenterX = transformedBounds.midX
                let transformedCenterY = transformedBounds.midY

                let offsetX = destCenterX - transformedCenterX
                let offsetY = destCenterY - transformedCenterY

                pixelTransform = CGAffineTransform(
                    a: transformWithoutTranslation.a,
                    b: transformWithoutTranslation.b,
                    c: transformWithoutTranslation.c,
                    d: transformWithoutTranslation.d,
                    tx: transformWithoutTranslation.tx + offsetX,
                    ty: transformWithoutTranslation.ty + offsetY
                )
            }

            let newRenderSize = CGSize(width: naturalHeight, height: naturalWidth)
            return (pixelTransform, newRenderSize)
        }
    }

    private static func applyResolutionPreset(size: CGSize, preset: String?) -> CGSize {
        guard let preset else {
            return size
        }

        let maxDimension: CGFloat
        switch preset.lowercased() {
        case "low", "360p":
            maxDimension = 360
        case "medium", "480p":
            maxDimension = 480
        case "high", "720p", "hd":
            maxDimension = 720
        case "veryhigh", "1080p", "fullhd":
            maxDimension = 1080
        case "ultrahigh", "2160p", "4k":
            maxDimension = 2160
        default:
            return size
        }

        let aspectRatio = size.width / size.height
        if size.width > size.height {
            if size.width > maxDimension {
                return CGSize(width: maxDimension, height: maxDimension / aspectRatio)
            }
        } else if size.height > maxDimension {
            return CGSize(width: maxDimension * aspectRatio, height: maxDimension)
        }

        return size
    }

    private static func getExportPreset(resolutionPreset: String?, renderSize: CGSize) -> String {
        let maxDimension = max(renderSize.width, renderSize.height)

        if let preset = resolutionPreset {
            switch preset.lowercased() {
            case "low", "360p":
                return AVAssetExportPresetLowQuality
            case "medium", "480p":
                return AVAssetExportPresetMediumQuality
            case "high", "720p", "hd":
                return AVAssetExportPresetHighestQuality
            case "veryhigh", "1080p", "fullhd":
                return AVAssetExportPreset1920x1080
            case "ultrahigh", "2160p", "4k":
                return AVAssetExportPreset3840x2160
            default:
                break
            }
        }

        if maxDimension <= 360 {
            return AVAssetExportPresetLowQuality
        } else if maxDimension <= 480 {
            return AVAssetExportPresetMediumQuality
        } else if maxDimension <= 1080 {
            return AVAssetExportPreset1920x1080
        } else {
            return AVAssetExportPreset3840x2160
        }
    }

    private static func getOutputFileType(outputFormat: String) -> AVFileType {
        switch outputFormat.lowercased() {
        case "mov":
            return .mov
        case "m4v":
            return .m4v
        default:
            return .mp4
        }
    }
}

private extension ConversionConfig {
    var frameRate: Double? {
        targetFps > 0 ? Double(targetFps) : nil
    }

    var rotateToPortrait: Bool {
        portraitEncodingEnabled
    }

    var resolutionPreset: String? {
        let maxDimension = max(targetWidth, targetHeight)
        switch maxDimension {
        case ...360:
            return "360p"
        case ...480:
            return "480p"
        case ...720:
            return "720p"
        case ...1080:
            return "1080p"
        default:
            return "4k"
        }
    }

    var outputFormat: String {
        switch videoMimeType.lowercased() {
        case "video/quicktime":
            return "mov"
        case "video/x-m4v":
            return "m4v"
        default:
            return "mp4"
        }
    }
}

import Foundation

/// Converts videos to target parameters and uploads them to a remote server.
public final class VideoKit: @unchecked Sendable {
    public init() {}

    /// Converts a local video file to the configured output parameters.
    ///
    /// - Parameters:
    ///   - inputURL: Source video file URL.
    ///   - outputPath: Destination file path. When empty, a path under the app caches directory is used.
    ///   - config: Conversion settings (resolution, fps, portrait encoding, etc.).
    ///   - onProgress: Callback with progress in the range 0.0–1.0.
    public func convert(
        inputURL: URL,
        outputPath: String,
        config: ConversionConfig = .default,
        onProgress: @escaping @Sendable (Float) -> Void = { _ in }
    ) async -> Result<Void, Error> {
        do {
            try await VideoConverter.convert(
                inputURL: inputURL,
                outputPath: outputPath,
                config: config,
                onProgress: onProgress
            )
            return .success(())
        } catch {
            return .failure(error)
        }
    }

    /// Uploads a local video file to a presigned URL (S3-compatible storage).
    ///
    /// - Parameters:
    ///   - filePath: Path to the local video file.
    ///   - url: Presigned upload URL.
    ///   - config: Upload settings (content type, HTTP method).
    ///   - onProgress: Callback with progress in the range 0.0–1.0.
    public func upload(
        filePath: String,
        url: String,
        config: UploadConfig = UploadConfig(),
        onProgress: @escaping @Sendable (Float) -> Void = { _ in }
    ) async -> Result<Void, Error> {
        do {
            try await VideoUploader.upload(
                filePath: filePath,
                url: url,
                config: config,
                onProgress: onProgress
            )
            return .success(())
        } catch {
            return .failure(error)
        }
    }

    /// Converts a video and uploads it in one call.
    ///
    /// Combined progress: 0–50% convert, 50–100% upload.
    public func convertAndUpload(
        inputURL: URL,
        uploadURL: String,
        outputPath: String? = nil,
        conversionConfig: ConversionConfig = .default,
        uploadConfig: UploadConfig = UploadConfig(),
        onProgress: @escaping @Sendable (Float) -> Void = { _ in }
    ) async -> Result<Void, Error> {
        let resolvedOutputPath = OutputPathResolver.resolveConvertOutputPath(
            inputURL: inputURL,
            outputPath: outputPath
        )

        let convertResult = await convert(
            inputURL: inputURL,
            outputPath: resolvedOutputPath,
            config: conversionConfig,
            onProgress: { progress in
                onProgress(progress / 2)
            }
        )
        if case .failure = convertResult {
            return convertResult
        }

        return await upload(
            filePath: resolvedOutputPath,
            url: uploadURL,
            config: uploadConfig,
            onProgress: { progress in
                onProgress(progress / 2 + 0.5)
            }
        )
    }
}

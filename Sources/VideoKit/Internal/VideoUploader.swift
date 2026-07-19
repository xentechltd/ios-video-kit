import Foundation

enum VideoUploader {
    static func upload(
        filePath: String,
        url: String,
        config: UploadConfig = UploadConfig(),
        onProgress: @escaping @Sendable (Float) -> Void = { _ in }
    ) async throws {
        let fileURL = URL(fileURLWithPath: filePath)
        let fileManager = FileManager.default

        guard fileManager.fileExists(atPath: filePath) else {
            throw VideoKitError.fileNotFound(filePath)
        }
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: filePath, isDirectory: &isDirectory), !isDirectory.boolValue else {
            throw VideoKitError.pathIsNotAFile(filePath)
        }
        guard !url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw VideoKitError.blankUploadURL
        }
        guard let uploadURL = URL(string: url) else {
            throw VideoKitError.invalidUploadURL(url)
        }

        let delegate = UploadProgressDelegate(onProgress: onProgress)
        let session = URLSession(
            configuration: .default,
            delegate: delegate,
            delegateQueue: nil
        )
        defer {
            session.finishTasksAndInvalidate()
        }

        var request = URLRequest(url: uploadURL)
        request.httpMethod = config.method
        request.setValue(config.contentType, forHTTPHeaderField: "Content-Type")

        let fileSize = try fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        request.setValue(String(fileSize), forHTTPHeaderField: "Content-Length")

        let (_, response) = try await session.upload(for: request, fromFile: fileURL)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw VideoKitError.uploadFailed(statusCode: nil, reason: "Invalid response type")
        }

        guard (200 ... 299).contains(httpResponse.statusCode) else {
            throw VideoKitError.uploadFailed(
                statusCode: httpResponse.statusCode,
                reason: HTTPURLResponse.localizedString(forStatusCode: httpResponse.statusCode)
            )
        }

        await MainActor.run {
            onProgress(1)
        }
    }
}

private final class UploadProgressDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    private let onProgress: @Sendable (Float) -> Void

    init(onProgress: @escaping @Sendable (Float) -> Void) {
        self.onProgress = onProgress
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didSendBodyData bytesSent: Int64,
        totalBytesSent: Int64,
        totalBytesExpectedToSend: Int64
    ) {
        let progress: Float
        if totalBytesExpectedToSend > 0 {
            progress = Float(totalBytesSent) / Float(totalBytesExpectedToSend)
        } else {
            progress = 0
        }

        DispatchQueue.main.async {
            self.onProgress(progress)
        }
    }
}

enum VideoKitError: Error, Equatable {
    case fileNotFound(String)
    case pathIsNotAFile(String)
    case blankUploadURL
    case invalidUploadURL(String)
    case noVideoTrack
    case compositionTrackCreationFailed
    case exportSessionCreationFailed
    case conversionFailed(reason: String)
    case uploadFailed(statusCode: Int?, reason: String)
}

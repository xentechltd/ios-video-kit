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

        var request = URLRequest(url: uploadURL)
        request.httpMethod = config.method
        request.setValue(config.contentType, forHTTPHeaderField: "Content-Type")

        let client = UploadClient(onProgress: onProgress)
        let response = try await client.upload(request: request, fileURL: fileURL)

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

/// Upload client that reports incremental progress via `URLSessionTask.progress`.
///
/// The async `URLSession.upload(for:fromFile:)` helper often delivers progress in a burst at
/// the end; an explicit `uploadTask` plus KVO on `Progress.fractionCompleted` is more reliable.
private final class UploadClient: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    private let onProgress: @Sendable (Float) -> Void
    private var session: URLSession?
    private var progressObservation: NSKeyValueObservation?
    private var continuation: CheckedContinuation<URLResponse, Error>?

    init(onProgress: @escaping @Sendable (Float) -> Void) {
        self.onProgress = onProgress
    }

    func upload(request: URLRequest, fileURL: URL) async throws -> URLResponse {
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation

            let session = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
            self.session = session

            let task = session.uploadTask(with: request, fromFile: fileURL)
            progressObservation = task.progress.observe(\.fractionCompleted, options: [.new, .initial]) { [weak self] progress, _ in
                guard let self else { return }
                let value = Float(progress.fractionCompleted)
                DispatchQueue.main.async {
                    self.onProgress(min(max(value, 0), 1))
                }
            }
            task.resume()
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        progressObservation?.invalidate()
        progressObservation = nil
        defer {
            self.session = nil
            session.finishTasksAndInvalidate()
        }

        if let error {
            continuation?.resume(throwing: error)
        } else if let response = task.response {
            continuation?.resume(returning: response)
        } else {
            continuation?.resume(throwing: VideoKitError.uploadFailed(statusCode: nil, reason: "Missing response"))
        }
        continuation = nil
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didSendBodyData bytesSent: Int64,
        totalBytesSent: Int64,
        totalBytesExpectedToSend: Int64
    ) {
        guard totalBytesExpectedToSend > 0 else { return }
        let value = Float(totalBytesSent) / Float(totalBytesExpectedToSend)
        DispatchQueue.main.async {
            self.onProgress(min(max(value, 0), 1))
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

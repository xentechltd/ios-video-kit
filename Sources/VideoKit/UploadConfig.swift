import Foundation

/// Configuration for uploading a video file to a remote endpoint.
public struct UploadConfig: Sendable, Equatable {
    public let contentType: String
    public let method: String

    public init(
        contentType: String = "video/mp4",
        method: String = "PUT"
    ) {
        self.contentType = contentType
        self.method = method
    }
}

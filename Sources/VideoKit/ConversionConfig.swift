import Foundation

/// Configuration for video conversion output parameters.
public struct ConversionConfig: Sendable, Equatable {
    public let targetWidth: Int
    public let targetHeight: Int
    public let targetFps: Int
    public let videoMimeType: String
    public let portraitEncodingEnabled: Bool

    public init(
        targetWidth: Int = 1080,
        targetHeight: Int = 1920,
        targetFps: Int = 15,
        videoMimeType: String = "video/avc",
        portraitEncodingEnabled: Bool = true
    ) {
        self.targetWidth = targetWidth
        self.targetHeight = targetHeight
        self.targetFps = targetFps
        self.videoMimeType = videoMimeType
        self.portraitEncodingEnabled = portraitEncodingEnabled
    }

    public static let `default` = ConversionConfig()
}

import VideoKit

struct ConversionConfigUIState: Equatable {
    var targetWidth: Int = 1080
    var targetHeight: Int = 1920
    var targetFps: Int = 15
    var videoMimeType: String = MIME_H264
    var portraitEncodingEnabled: Bool = true

    func toConversionConfig() -> ConversionConfig {
        ConversionConfig(
            targetWidth: targetWidth,
            targetHeight: targetHeight,
            targetFps: targetFps,
            videoMimeType: videoMimeType,
            portraitEncodingEnabled: portraitEncodingEnabled
        )
    }
}

enum ResolutionPreset: CaseIterable, Identifiable {
    case portrait1080
    case portrait720
    case landscape1080
    case square1080
    case custom

    var id: Self { self }

    var label: String {
        switch self {
        case .portrait1080: return "1080×1920"
        case .portrait720: return "720×1280"
        case .landscape1080: return "1920×1080"
        case .square1080: return "1080×1080"
        case .custom: return "Custom"
        }
    }

    var width: Int? {
        switch self {
        case .portrait1080: return 1080
        case .portrait720: return 720
        case .landscape1080: return 1920
        case .square1080: return 1080
        case .custom: return nil
        }
    }

    var height: Int? {
        switch self {
        case .portrait1080: return 1920
        case .portrait720: return 1280
        case .landscape1080: return 1080
        case .square1080: return 1080
        case .custom: return nil
        }
    }

    static func resolve(width: Int, height: Int) -> ResolutionPreset {
        allCases.first { preset in
            preset != .custom && preset.width == width && preset.height == height
        } ?? .custom
    }
}

let MIME_H264 = "video/avc"
let MIME_HEVC = "video/hevc"

func formatFpsLabel(_ fps: Int) -> String {
    fps <= 0 ? "Original (no limit)" : "\(fps) fps"
}

func formatFileSize(_ bytes: Int64) -> String {
    if bytes < 1024 { return "\(bytes) B" }
    let kb = Double(bytes) / 1024
    if kb < 1024 { return String(format: "%.1f KB", kb) }
    let mb = kb / 1024
    return String(format: "%.1f MB", mb)
}

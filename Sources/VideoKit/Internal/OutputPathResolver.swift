import Foundation

enum OutputPathResolver {
    static func resolveConvertOutputPath(inputURL: URL, outputPath: String?) -> String {
        if let outputPath, !outputPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return outputPath
        }

        let fileName = "converted_\(resolveOriginalFileName(inputURL: inputURL))"
        let outputDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("videokit", isDirectory: true)
        try? FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)
        return outputDir.appendingPathComponent(fileName).path
    }

    private static func resolveOriginalFileName(inputURL: URL) -> String {
        let lastPathComponent = inputURL.lastPathComponent
        if !lastPathComponent.isEmpty, lastPathComponent != "/" {
            return ensureVideoExtension(sanitizeFileName(lastPathComponent))
        }
        return "video.mp4"
    }

    private static func sanitizeFileName(_ name: String) -> String {
        name.replacingOccurrences(of: "[\\\\/]", with: "_", options: .regularExpression)
    }

    private static func ensureVideoExtension(_ name: String) -> String {
        name.contains(".") ? name : "\(name).mp4"
    }
}

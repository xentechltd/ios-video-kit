import XCTest
@testable import VideoKit

final class VideoKitTests: XCTestCase {
    func testOutputPathResolverUsesProvidedPath() {
        let resolved = OutputPathResolver.resolveConvertOutputPath(
            inputURL: URL(fileURLWithPath: "/tmp/holiday.mp4"),
            outputPath: "/tmp/custom_output.mp4"
        )

        XCTAssertEqual(resolved, "/tmp/custom_output.mp4")
    }

    func testOutputPathResolverGeneratesConvertedFileName() {
        let resolved = OutputPathResolver.resolveConvertOutputPath(
            inputURL: URL(fileURLWithPath: "/tmp/holiday.mp4"),
            outputPath: nil
        )

        XCTAssertTrue(resolved.hasSuffix("converted_holiday.mp4"))
        XCTAssertTrue(resolved.contains("videokit"))
    }

    func testUploadFailsForMissingFile() async {
        let missingPath = "/tmp/does-not-exist-\(UUID().uuidString).mp4"
        let result = await VideoKit().upload(
            filePath: missingPath,
            url: "https://example.com/upload"
        )

        guard case .failure(let error) = result else {
            return XCTFail("Expected upload to fail")
        }

        XCTAssertEqual(error as? VideoKitError, .fileNotFound(missingPath))
    }

    func testUploadFailsForBlankURL() async throws {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("videokit-test-\(UUID().uuidString).mp4")
        FileManager.default.createFile(atPath: tempURL.path, contents: Data([0x00]))
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let result = await VideoKit().upload(
            filePath: tempURL.path,
            url: "   "
        )

        guard case .failure(let error) = result else {
            return XCTFail("Expected upload to fail")
        }

        XCTAssertEqual(error as? VideoKitError, .blankUploadURL)
    }
}

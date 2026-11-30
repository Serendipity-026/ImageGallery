import Foundation
import Testing
@testable import ImageGallery

@Suite(.serialized)
struct ImageContentValidatorTests {
    private let supportedExtensions = ImageImporter.supportedImageExtensions

    @Test func acceptsDecodableImageMatchingItsExtension() throws {
        let url = try writeFixture(named: "valid.gif", data: validGIFData)
        defer { try? FileManager.default.removeItem(at: url) }

        let result = try ImageContentValidator.validate(at: url, supportedExtensions: supportedExtensions)
        #expect(result.width == 1)
        #expect(result.height == 1)
        #expect(result.preferredExtension == "gif")
    }

    @Test func rejectsUnreadableFileBeforeItCanBeImported() throws {
        let url = try writeFixture(named: "not-an-image.jpg", data: Data("not image bytes".utf8))
        defer { try? FileManager.default.removeItem(at: url) }

        #expect(throws: ImageContentValidator.ValidationError.self) {
            _ = try ImageContentValidator.validate(at: url, supportedExtensions: supportedExtensions)
        }
    }

    @Test func acceptsDecodableImageWhoseBytesDisagreeWithExtension() throws {
        let url = try writeFixture(named: "actually-a-gif.jpg", data: validGIFData)
        defer { try? FileManager.default.removeItem(at: url) }

        let result = try ImageContentValidator.validate(at: url, supportedExtensions: supportedExtensions)
        #expect(result.width == 1)
        #expect(result.height == 1)
        // The stored name follows the bytes, not the misleading source name.
        #expect(result.preferredExtension == "gif")
    }

    private var validGIFData: Data {
        Data(base64Encoded: "R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==")!
    }

    private func writeFixture(named name: String, data: Data) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("ImageContentValidatorTests-\(UUID().uuidString)-\(name)")
        try data.write(to: url)
        return url
    }
}

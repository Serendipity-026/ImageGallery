import Foundation
import Testing
@testable import ImageGallery

struct MediaFileValidatorTests {
    @Test func validatesWebLocationFilesWithoutLoadingThePage() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("link.webloc")
        func write(_ value: String) throws {
            let data = try PropertyListSerialization.data(fromPropertyList: ["URL": value], format: .xml, options: 0)
            try data.write(to: file)
        }
        try write("https://example.com/page?x=1#section")
        #expect(try await MediaFileValidator.validate(at: file).kind == .webLink)
        for invalid in ["file:///tmp/private", "javascript:alert(1)", "https://user:secret@example.com/"] {
            try write(invalid)
            await #expect(throws: (any Error).self) { try await MediaFileValidator.validate(at: file) }
        }
        try Data(repeating: 65, count: 65_537).write(to: file)
        await #expect(throws: (any Error).self) { try await MediaFileValidator.validate(at: file) }
    }
    @Test func acceptsMarkdownAndRejectsDisguisedOfficeFiles() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let markdown = dir.appendingPathComponent("note.md")
        try Data("# 测试".utf8).write(to: markdown)
        #expect(try await MediaFileValidator.validate(at: markdown).kind == .document)
        let fake = dir.appendingPathComponent("fake.docx")
        try Data("not a document".utf8).write(to: fake)
        await #expect(throws: (any Error).self) { try await MediaFileValidator.validate(at: fake) }
    }

    @Test func officePackagesRequireMatchingDocumentParts() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let fixtures = [
            ("docx", "UEsDBBQAAAAIAOByfl3HHBc8CgAAAAgAAAATAAAAW0NvbnRlbnRfVHlwZXNdLnhtbLMJqSxILda3AwBQSwMEFAAAAAgA4HJ+XRFe50wJAAAABwAAABEAAAB3b3JkL2RvY3VtZW50LnhtbLMpys8v0bcDAFBLAQIUAxQAAAAIAOByfl3HHBc8CgAAAAgAAAATAAAAAAAAAAAAAACAAQAAAABbQ29udGVudF9UeXBlc10ueG1sUEsBAhQDFAAAAAgA4HJ+XRFe50wJAAAABwAAABEAAAAAAAAAAAAAAIABOwAAAHdvcmQvZG9jdW1lbnQueG1sUEsFBgAAAAACAAIAgAAAAHMAAAAAAA=="),
            ("xlsx", "UEsDBBQAAAAIAOByfl3HHBc8CgAAAAgAAAATAAAAW0NvbnRlbnRfVHlwZXNdLnhtbLMJqSxILda3AwBQSwMEFAAAAAgA4HJ+XRFe50wJAAAABwAAAA8AAAB4bC93b3JrYm9vay54bWyzKcrPL9G3AwBQSwECFAMUAAAACADgcn5dxxwXPAoAAAAIAAAAEwAAAAAAAAAAAAAAgAEAAAAAW0NvbnRlbnRfVHlwZXNdLnhtbFBLAQIUAxQAAAAIAOByfl0RXudMCQAAAAcAAAAPAAAAAAAAAAAAAACAATsAAAB4bC93b3JrYm9vay54bWxQSwUGAAAAAAIAAgB+AAAAcQAAAAAA"),
            ("pptx", "UEsDBBQAAAAIAOByfl3HHBc8CgAAAAgAAAATAAAAW0NvbnRlbnRfVHlwZXNdLnhtbLMJqSxILda3AwBQSwMEFAAAAAgA4HJ+XRFe50wJAAAABwAAABQAAABwcHQvcHJlc2VudGF0aW9uLnhtbLMpys8v0bcDAFBLAQIUAxQAAAAIAOByfl3HHBc8CgAAAAgAAAATAAAAAAAAAAAAAACAAQAAAABbQ29udGVudF9UeXBlc10ueG1sUEsBAhQDFAAAAAgA4HJ+XRFe50wJAAAABwAAABQAAAAAAAAAAAAAAIABOwAAAHBwdC9wcmVzZW50YXRpb24ueG1sUEsFBgAAAAACAAIAgwAAAHYAAAAAAA==")
        ]
        for (ext, base64) in fixtures {
            let url = root.appendingPathComponent("valid.\(ext)")
            try #require(Data(base64Encoded: base64)).write(to: url)
            #expect(try await MediaFileValidator.validate(at: url).kind == .document)
            let wrong = root.appendingPathComponent("wrong.\(ext == "docx" ? "xlsx" : "docx")")
            try #require(Data(base64Encoded: base64)).write(to: wrong)
            await #expect(throws: (any Error).self) { try await MediaFileValidator.validate(at: wrong) }
        }
    }

    @Test func readsRealWaveFile() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).wav")
        defer { try? FileManager.default.removeItem(at: file) }
        // 800 mono PCM samples at 8 kHz, little endian 16-bit silence.
        var data = Data([0x52,0x49,0x46,0x46,0x64,0x06,0x00,0x00,0x57,0x41,0x56,0x45,
                         0x66,0x6d,0x74,0x20,0x10,0x00,0x00,0x00,0x01,0x00,0x01,0x00,
                         0x40,0x1f,0x00,0x00,0x80,0x3e,0x00,0x00,0x02,0x00,0x10,0x00,
                         0x64,0x61,0x74,0x61,0x40,0x06,0x00,0x00])
        data.append(Data(repeating: 0, count: 1600))
        try data.write(to: file)
        let result = try await MediaFileValidator.validate(at: file)
        #expect(result.kind == .audio)
        #expect(abs((result.durationSeconds ?? 0) - 0.1) < 0.01)
        // A real audio track renamed as video must not be accepted as video.
        let mismatched = file.deletingPathExtension().appendingPathExtension("mp4")
        defer { try? FileManager.default.removeItem(at: mismatched) }
        try data.write(to: mismatched)
        do {
            _ = try await MediaFileValidator.validate(at: mismatched)
            Issue.record("Audio-only data must not be accepted as video")
        } catch let error as MediaFileValidator.ValidationError {
            #expect(error == .missingExpectedTrack || error == .unreadableMedia)
        }
    }

    @Test func rejectsFakeAudioAndNonMedia() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).mp3")
        defer { try? FileManager.default.removeItem(at: file) }
        try Data("not an audio file".utf8).write(to: file)
        await #expect(throws: (any Error).self) { try await MediaFileValidator.validate(at: file) }
        await #expect(throws: MediaFileValidator.ValidationError.unsupportedFile) {
            try await MediaFileValidator.validate(at: URL(string: "https://example.com/a.mp3")!)
        }
    }
}

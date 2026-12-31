import AppKit
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
@Suite(.serialized)
struct MixedLibraryTests {
    init() {
        MarkdownPageThumbnailRenderer.installDocumentCoverRenderer()
    }

    private func makePDF() throws -> Data {
        let data = NSMutableData()
        var bounds = CGRect(x: 0, y: 0, width: 240, height: 320)
        let sink = try #require(CGDataConsumer(data: data))
        let pdf = try #require(CGContext(consumer: sink, mediaBox: &bounds, nil))
        pdf.beginPDFPage(nil)
        pdf.fill(CGRect(x: 20, y: 20, width: 150, height: 20))
        pdf.endPDFPage()
        pdf.closePDF()
        return data as Data
    }

    @Test func failedRendersAreBoundedAndScopedToOneRevision() async throws {
        let cache = ThumbnailFailureCache(capacity: 2)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try Data([1]).write(to: url)
        let modified = try #require(LocalFileRevision(url)).modified
        for size in [160, 320, 640] {
            let attempt = await cache.begin(url, pixelSize: size)
            await cache.record(try #require(attempt))
            #expect(await cache.begin(url, pixelSize: size) == nil)
        }
        #expect(await cache.begin(url, pixelSize: 160) != nil)
        #expect(await cache.begin(url, pixelSize: 640) == nil)
        try Data([2]).write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: url.path)
        #expect(await cache.begin(url, pixelSize: 640) != nil)
    }

    @Test func repairedFilesCanRenderAtTheSamePathAndSize() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let audio = root.appendingPathComponent("sound.wav")
        let video = root.appendingPathComponent("clip.mp4")
        let pdf = root.appendingPathComponent("page.pdf")
        defer {
            for url in [audio, video, pdf] { ThumbnailCache.shared.invalidate(url: url) }
        }
        try Data("broken".utf8).write(to: pdf)
        #expect(await VideoThumbnailGenerator.image(at: video, maxPixelSize: 160) == nil)
        #expect(await DocumentThumbnailGenerator.image(at: pdf, maxPixelSize: 160) == nil)
        _ = await AudioThumbnailGenerator.image(at: audio, maxPixelSize: 160)
        try TestPaths.silentWave.write(to: audio)
        let recovered = await AudioThumbnailGenerator.image(at: audio, maxPixelSize: 160)
        let cover = try #require(recovered)
        #expect(AudioThumbnailGenerator.details(of: cover)?.duration != nil)
        try FileManager.default.copyItem(at: #require(TestPaths.viewerRecording), to: video)
        try makePDF().write(to: pdf, options: .atomic)
        #expect(await VideoThumbnailGenerator.image(at: video, maxPixelSize: 160) != nil)
        #expect(await DocumentThumbnailGenerator.image(at: pdf, maxPixelSize: 160) != nil)
    }

    @Test func mixedDirectorySurvivesSourceRemovalAndSelectiveRetry() async throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let input = root.appendingPathComponent("混合 素材")
        let nested = input.appendingPathComponent("文档")
        try fm.createDirectory(at: nested, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        let png = try #require(Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC"))
        try png.write(to: input.appendingPathComponent("现场.PNG"))
        try fm.copyItem(at: #require(TestPaths.viewerRecording), to: input.appendingPathComponent("现场.mp4"))
        try TestPaths.silentWave.write(to: input.appendingPathComponent("录音.wav"))
        try makePDF().write(to: nested.appendingPathComponent("手册.PDF"))
        try fm.copyItem(at: #require(TestPaths.featureGuide), to: nested.appendingPathComponent("手册.md"))
        let bad = ["坏图.png", "坏视频.mp4", "坏录音.m4a", "坏文档.pdf", "坏笔记.md"]
        for name in bad { try Data([0xff, 0, 0xff]).write(to: input.appendingPathComponent(name)) }
        let store = root.appendingPathComponent("mixed.store")
        func openStore() throws -> ModelContainer {
            try ModelContainer(for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
                               configurations: ModelConfiguration(url: store))
        }
        let storage = PhotoStorage(rootDirectory: root.appendingPathComponent("library"))
        let ids: Set<UUID>
        do {
            let container = try openStore()
            let dependencies = ImportViewModel.Dependencies(
                context: .init(modelContext: { container.mainContext }, currentFolder: { nil }), feedback: .disconnected)
            let model = ImportViewModel(settings: UserSettings(defaults: FakeUserDefaults()),
                                        photoStorage: storage, dependencies: dependencies)
            await model.importPhotos(urls: [input])
            let report = try #require(model.lastImportReport)
            #expect(report.importedCount == 5)
            #expect(report.failedCount == bad.count)
            #expect(Set(report.entries.filter { $0.outcome == .failed }.map(\.filename)) == Set(bad))
            #expect(report.offersFileReselection)
            let firstContext = ModelContext(container)
            let original = try firstContext.fetch(FetchDescriptor<Photo>())
            #expect(original.count == 5)
            ids = Set(original.map(\.id))
            let repaired = input.appendingPathComponent("坏笔记.md")
            try Data("# 已恢复".utf8).write(to: repaired)
            await model.importPhotos(urls: [repaired])
            #expect(model.lastImportReport?.importedCount == 1)
            #expect(model.lastImportReport?.failedCount == 0)
        }
        try fm.removeItem(at: input)
        let reopened = try openStore()
        let context = reopened.mainContext
        let photos = try context.fetch(FetchDescriptor<Photo>())
        #expect(photos.count == 6)
        let paths = try PhotoFileReferenceIndex.paths(in: context)
        let copies = try fm.contentsOfDirectory(at: storage.photosDirectory, includingPropertiesForKeys: nil,
                                                options: [.skipsHiddenFiles])
        #expect(paths.count == 6)
        #expect(paths == Set(copies.map { PhotoFileReferenceIndex.path(for: $0) }))
        #expect(ids.isSubset(of: Set(photos.map(\.id))))
        func matches(_ kind: LibraryMediaKind, _ text: String, format: DocumentFormat? = nil) -> [String] {
            PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: text, sortOption: .filenameAsc,
                                filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false,
                                filterLargeFiles: false, filterInTrash: false, selectedMediaKind: kind,
                                selectedDocumentFormat: format).map(\.filename)
        }
        #expect(matches(.image, "现场") == ["现场.png"])
        #expect(matches(.video, "现场") == ["现场.mp4"])
        #expect(matches(.audio, "录音") == ["录音.wav"])
        #expect(matches(.document, "手册", format: .pdf) == ["手册.PDF"])
        #expect(matches(.document, "手册", format: .markdown) == ["手册.md"])
        #expect(matches(.document, "坏", format: .markdown) == ["坏笔记.md"])
        for photo in photos {
            let url = photo.fileURL
            ThumbnailCache.shared.invalidate(url: url)
            defer { ThumbnailCache.shared.invalidate(url: url) }
            #expect(storage.isManagedPhotoFile(url))
            let image: NSImage?
            switch LibraryMediaKind.candidate(for: url) {
            case .video: image = await VideoThumbnailGenerator.image(at: url, maxPixelSize: 160)
            case .audio: image = await AudioThumbnailGenerator.image(at: url, maxPixelSize: 160)
            case .document: image = await DocumentThumbnailGenerator.image(at: url, maxPixelSize: 160)
            case .image: image = await ImageLoader.loadImageAsync(at: url, maxPixelSize: 160)
            default: image = nil
            }
            #expect(image != nil, "Missing thumbnail for \(photo.filename)")
        }
    }
    @Test func missingFilesRecoverIndependentlyAndRejectOtherKinds() async throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at: root) }
        let storage = PhotoStorage(rootDirectory: root)
        let container = try ModelContainer(for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        func add(_ ext: String) -> Photo {
            let url = storage.photosDirectory.appendingPathComponent("记录." + ext)
            let photo = Photo(filename: url.lastPathComponent, fileURL: url, fileSize: 1, width: 0, height: 0)
            photo.rating = 4
            context.insert(photo)
            return photo
        }
        let pdf = add("pdf"), audio = add("wav"), video = add("mp4"), note = add("md")
        try fm.copyItem(at: #require(TestPaths.viewerRecording), to: video.fileURL)
        try Data("# 记录".utf8).write(to: note.fileURL)
        try context.save()
        func scan(_ previous: Set<UUID>) async throws -> ExternalFileAvailabilitySnapshot {
            try await LibraryFileScan.shared.read {
                try ExternalFileAvailabilitySnapshot.scan(container: container, previous: previous)
            }
        }
        #expect(PhotoRelinkingService.acceptsReplacement(
            for: note.fileURL, candidate: root.appendingPathComponent("记录.MARKDOWN")))
        let first = try await scan([])
        #expect(first.unavailable == [audio.id, pdf.id])
        func replace(_ original: Photo, with url: URL) async throws {
            _ = try await PhotoRelinkingService.replace(
                photoID: original.id, expectedURL: original.fileURL, sourceURL: url,
                validate: { source in
                    _ = try await MediaFileValidator.validate(at: source)
                    return source.pathExtension.lowercased()
                },
                storage: storage, container: container, preferredTimeSource: .importedAt,
                readsEXIF: false, didCommit: { $0.publish(to: original) })
        }
        for (missing, wrong) in [(audio, video), (pdf, note)] {
            let originalName = missing.filename
            do {
                try await replace(missing, with: wrong.fileURL)
                Issue.record("Unexpected replacement of \(originalName) with \(wrong.filename)")
                return
            } catch PhotoRelinkingService.ChangeError.incompatibleType {
                #expect(!fm.fileExists(atPath: missing.fileURL.path))
            }
        }
        let unchanged = try await scan(first.unavailable)
        #expect(unchanged.unavailable == first.unavailable)
        #expect(unchanged.urlsByPhotoID.isEmpty)
        #expect(try fm.contentsOfDirectory(atPath: storage.photosDirectory.path).count == 2)
        try makePDF().write(to: pdf.fileURL)
        let partial = try await scan(first.unavailable)
        #expect(partial.unavailable == [audio.id])
        #expect(partial.urlsByPhotoID == [pdf.id: pdf.fileURL])
        let source = root.appendingPathComponent("录音.WAV")
        try TestPaths.silentWave.write(to: source)
        try await replace(audio, with: source)
        try fm.removeItem(at: source)
        let final = try await scan(partial.unavailable)
        #expect(final.unavailable.isEmpty)
        #expect(final.urlsByPhotoID == [audio.id: audio.fileURL])
        #expect(storage.isManagedPhotoFile(audio.fileURL))
        #expect(try Data(contentsOf: audio.fileURL) == TestPaths.silentWave)
        let reader = ModelContext(container)
        let persisted = try reader.fetch(FetchDescriptor<Photo>())
        #expect(persisted.count == 4)
        #expect(persisted.first { $0.id == audio.id }?.rating == 4)
        #expect(persisted.first { $0.id == audio.id }?.fileURL == audio.fileURL)
    }
}

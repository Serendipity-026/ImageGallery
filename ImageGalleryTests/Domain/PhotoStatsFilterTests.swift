//
//  PhotoStatsFilterTests.swift
//  ImageGalleryTests
//
//  V4.36.x: 4 个纯函数 helper 的单元测试
//  - folderFilter (OR 语义；folder=nil 排除)
//  - tagFilter (OR 语义；无 tag 排除)
//  - shapeFilter (OR 语义；从 width/height 派生)
//  - ratingFilter (≥N 星；等于也算过)
//
//  设计：纯函数 + 直接构造 Photo，零 SwiftData 依赖
//  测 20 个 case × 4 helper
//

import Testing
import Foundation
@testable import ImageGallery

struct PhotoStatsFilterTests {

    @Test func emptySmartProjectCountExcludesTrashedMaterials() {
        let active = makePhoto()
        let trashed = makePhoto(); trashed.trashedAt = .now
        let photos = [active, trashed]
        let visible = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false,
            filterInTrash: false, smartFolderFilter: .empty)
        #expect(visible.map(\.id) == [active.id])
        #expect(PhotoStats.smartFolderCount(photos, smartFolderFilter: .empty) == visible.count)
    }

    @Test func combinedMaterialFiltersMatchSavedSmartProjectAndItsCount() throws {
        let folderA = makeFolder(), folderB = makeFolder()
        let tagA = makeTag(), tagB = makeTag()
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let image = makePhoto(rating: 0, fileSize: 3_000_000)
        image.colorLabel = "red"; image.tags = [tagA, tagB]; image.importedAt = date
        let pdf = Photo(filename: "test.pdf", fileURL: URL(fileURLWithPath: "/tmp/combined.pdf"), fileSize: 3_000_000, width: 0, height: 0)
        pdf.tags = [tagA, tagB]; pdf.importedAt = date
        let wrongTag = makePhoto(rating: 0, fileSize: 3_000_000)
        wrongTag.tags = [tagA]; wrongTag.colorLabel = "red"; wrongTag.importedAt = date
        let wrongDate = makePhoto(rating: 0, fileSize: 3_000_000)
        wrongDate.tags = [tagA, tagB]; wrongDate.colorLabel = "red"; wrongDate.importedAt = date.addingTimeInterval(-2)
        let photos = [image, pdf, wrongTag, wrongDate]
        let memberships: [UUID: Set<UUID>] = [image.id: [folderA.id], pdf.id: [folderB.id], wrongTag.id: [folderA.id], wrongDate.id: [folderB.id]]
        var filter = FilterState(folders: [folderA.id, folderB.id], tags: [tagA.id, tagB.id], mediaKind: .document,
            colorLabel: "red", sizeRange: .from1To10MB, documentFormat: .pdf,
            importedFrom: date.addingTimeInterval(-1), importedBefore: date.addingTimeInterval(1), tagMatchMode: .all, unratedOnly: true)
        filter.colorLabels.insert("none")
        filter.setMediaKindOption(.image, selected: true)
        let restored = try JSONDecoder().decode(FilterState.self, from: JSONEncoder().encode(filter))
        let direct = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false, filterInTrash: false,
            selectedFolderIDs: restored.folders, selectedTagIDs: restored.tags, selectedTagMatchMode: restored.tagMatchMode,
            selectedShapes: restored.shapes, minRating: restored.minRating, unratedOnly: restored.unratedOnly,
            selectedMediaKinds: restored.mediaKinds, selectedColorLabels: restored.colorLabels, selectedSizeRange: restored.sizeRange,
            selectedDocumentFormats: restored.documentFormats, importedFrom: restored.importedFrom, importedBefore: restored.importedBefore,
            albumIDsByPhotoID: memberships)
        let smart = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false, filterInTrash: false,
            smartFolderFilter: restored, albumIDsByPhotoID: memberships)
        #expect(Set(direct.map(\.id)) == Set([image.id, pdf.id]))
        #expect(Set(smart.map(\.id)) == Set(direct.map(\.id)))
        #expect(PhotoStats.smartFolderCount(photos, smartFolderFilter: restored, albumIDsByPhotoID: memberships) == direct.count)
    }

    @Test func unratedFilteringCombinesWithTypeAndSmartProjects() throws {
        let unratedImage = makePhoto(rating: 0)
        let ratedImage = makePhoto(rating: 3)
        let unratedVideo = Photo(filename: "v.mp4", fileURL: URL(fileURLWithPath: "/tmp/v.mp4"), fileSize: 1, width: 0, height: 0)
        let photos = [unratedImage, ratedImage, unratedVideo]
        let filter = FilterState(mediaKind: .image, unratedOnly: true)
        let restored = try JSONDecoder().decode(FilterState.self, from: JSONEncoder().encode(filter))
        let direct = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false,
            filterInTrash: false, unratedOnly: true, selectedMediaKinds: restored.mediaKinds)
        let smart = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false,
            filterInTrash: false, smartFolderFilter: restored)
        #expect(direct.map(\.id) == [unratedImage.id])
        #expect(smart.map(\.id) == direct.map(\.id))
        #expect(PhotoStats.smartFolderCount(photos, smartFolderFilter: restored) == direct.count)
    }

    @Test func multipleDocumentFormatsPreserveOtherSelectedMedia() throws {
        let image = makePhoto()
        let pdf = Photo(filename: "p.pdf", fileURL: URL(fileURLWithPath: "/tmp/p.pdf"), fileSize: 1, width: 0, height: 0)
        let word = Photo(filename: "w.docx", fileURL: URL(fileURLWithPath: "/tmp/w.docx"), fileSize: 1, width: 0, height: 0)
        let excel = Photo(filename: "e.xlsx", fileURL: URL(fileURLWithPath: "/tmp/e.xlsx"), fileSize: 1, width: 0, height: 0)
        let photos = [image, pdf, word, excel]
        var filter = FilterState(mediaKind: .document, documentFormat: .pdf)
        filter.documentFormats.insert(.word)
        filter.setMediaKindOption(.image, selected: true)
        let restored = try JSONDecoder().decode(FilterState.self, from: JSONEncoder().encode(filter))
        let direct = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false,
            filterInTrash: false, selectedMediaKinds: restored.mediaKinds, selectedDocumentFormats: restored.documentFormats)
        let smart = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false,
            filterInTrash: false, smartFolderFilter: restored)
        #expect(Set(direct.map(\.id)) == Set([image.id, pdf.id, word.id]))
        #expect(Set(smart.map(\.id)) == Set(direct.map(\.id)))
        #expect(PhotoStats.smartFolderCount(photos, smartFolderFilter: restored) == direct.count)
    }

    @Test func documentFormatOnlyConstrainsDocumentsInMixedMediaSelection() throws {
        let image = makePhoto()
        let video = Photo(filename: "v.mp4", fileURL: URL(fileURLWithPath: "/tmp/v.mp4"), fileSize: 1, width: 0, height: 0)
        let pdf = Photo(filename: "p.pdf", fileURL: URL(fileURLWithPath: "/tmp/p.pdf"), fileSize: 1, width: 0, height: 0)
        let word = Photo(filename: "w.docx", fileURL: URL(fileURLWithPath: "/tmp/w.docx"), fileSize: 1, width: 0, height: 0)
        let photos = [image, video, pdf, word]
        var filter = FilterState(mediaKind: .document, documentFormat: .pdf)
        filter.setMediaKindOption(.image, selected: true)
        filter.setMediaKindOption(.video, selected: true)
        let restored = try JSONDecoder().decode(FilterState.self, from: JSONEncoder().encode(filter))
        let direct = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false,
            filterInTrash: false, selectedMediaKinds: restored.mediaKinds, selectedDocumentFormat: restored.documentFormat)
        let smart = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false,
            filterInTrash: false, smartFolderFilter: restored)
        #expect(Set(direct.map(\.id)) == Set([image.id, video.id, pdf.id]))
        #expect(Set(smart.map(\.id)) == Set(direct.map(\.id)))
        #expect(PhotoStats.smartFolderCount(photos, smartFolderFilter: restored) == direct.count)
    }

    @Test func multipleColorsCombineWithMediaKindsAndSmartProjects() throws {
        let red = makePhoto(); red.colorLabel = "red"
        let blue = makePhoto(); blue.colorLabel = "blue"
        let none = makePhoto()
        let video = Photo(filename: "v.mp4", fileURL: URL(fileURLWithPath: "/tmp/v.mp4"), fileSize: 1, width: 0, height: 0)
        video.colorLabel = "red"
        let photos = [red, blue, none, video]
        var filter = FilterState(mediaKind: .image, colorLabel: "red")
        filter.colorLabels.insert("none")
        let restored = try JSONDecoder().decode(FilterState.self, from: JSONEncoder().encode(filter))
        let direct = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false,
            filterInTrash: false, selectedMediaKinds: restored.mediaKinds, selectedColorLabels: restored.colorLabels)
        let smart = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false,
            filterInTrash: false, smartFolderFilter: restored)
        #expect(Set(direct.map(\.id)) == Set([red.id, none.id]))
        #expect(Set(smart.map(\.id)) == Set(direct.map(\.id)))
        #expect(PhotoStats.smartFolderCount(photos, smartFolderFilter: restored) == direct.count)
    }

    @Test func multipleMaterialKindsUseOrAndSmartCountsAgree() throws {
        let image = makePhoto()
        let video = Photo(filename: "v.mp4", fileURL: URL(fileURLWithPath: "/tmp/v.mp4"), fileSize: 1, width: 0, height: 0)
        let document = Photo(filename: "d.pdf", fileURL: URL(fileURLWithPath: "/tmp/d.pdf"), fileSize: 1, width: 0, height: 0)
        let unknown = Photo(filename: "m.unknownext", fileURL: URL(fileURLWithPath: "/tmp/m.unknownext"), fileSize: 1, width: 0, height: 0)
        let photos = [image, video, document, unknown]
        var filter = FilterState(mediaKind: .image)
        filter.setMediaKindOption(.video, selected: true)
        let restored = try JSONDecoder().decode(FilterState.self, from: JSONEncoder().encode(filter))
        let direct = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false,
            filterInTrash: false, selectedMediaKinds: restored.mediaKinds)
        let smart = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false,
            filterInTrash: false, smartFolderFilter: restored)
        #expect(Set(direct.map(\.id)) == Set([image.id, video.id]))
        #expect(Set(smart.map(\.id)) == Set(direct.map(\.id)))
        #expect(PhotoStats.smartFolderCount(photos, smartFolderFilter: restored) == direct.count)
    }

    @Test func tagMatchModeAgreesBetweenDirectAndSmartProjectResults() throws {
        let a = makeTag(), b = makeTag()
        let one = makePhoto(); one.tags.append(a)
        let both = makePhoto(); both.tags.append(a); both.tags.append(b)
        let neither = makePhoto()
        let photos = [one, both, neither]
        let ids = Set([a.id, b.id])
        let filter = FilterState(tags: ids, tagMatchMode: .all)
        let restored = try JSONDecoder().decode(FilterState.self, from: JSONEncoder().encode(filter))
        let all = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false,
            filterInTrash: false, selectedTagIDs: ids, selectedTagMatchMode: .all)
        let any = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false,
            filterInTrash: false, selectedTagIDs: ids, selectedTagMatchMode: .any)
        let smart = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false,
            filterInTrash: false, smartFolderFilter: restored)
        #expect(all.map(\.id) == [both.id])
        #expect(Set(any.map(\.id)) == Set([one.id, both.id]))
        #expect(smart.map(\.id) == all.map(\.id))
        #expect(PhotoStats.smartFolderCount(photos, smartFolderFilter: restored) == all.count)
    }

    @Test func importDateMatchesDirectFilteringAndSmartProjectCount() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let end = start.addingTimeInterval(3600)
        let before = makePhoto(); before.importedAt = start.addingTimeInterval(-1)
        let inside = makePhoto(); inside.importedAt = start
        let after = makePhoto(); after.importedAt = end
        let photos = [before, inside, after]
        let filter = FilterState(importedFrom: start, importedBefore: end)
        let direct = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false,
            filterInTrash: false, importedFrom: start, importedBefore: end)
        let smart = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false,
            filterInTrash: false, smartFolderFilter: filter)
        #expect(direct.map(\.id) == [inside.id])
        #expect(smart.map(\.id) == direct.map(\.id))
        #expect(PhotoStats.smartFolderCount(photos, smartFolderFilter: filter) == direct.count)
    }

    @Test func documentFormatsMatchVariantsAndSmartFolderResults() throws {
        func file(_ ext: String) -> URL { URL(fileURLWithPath: "/tmp/test.\(ext)") }
        #expect(DocumentFormat.word.matches(file("DOC")))
        #expect(DocumentFormat.word.matches(file("docx")))
        #expect(DocumentFormat.excel.matches(file("xls")))
        #expect(DocumentFormat.excel.matches(file("xlsx")))
        #expect(DocumentFormat.powerpoint.matches(file("ppt")))
        #expect(DocumentFormat.powerpoint.matches(file("pptx")))
        #expect(DocumentFormat.markdown.matches(file("md")))
        #expect(DocumentFormat.markdown.matches(file("markdown")))
        #expect(!DocumentFormat.pdf.matches(file("docx")))
        let word = Photo(filename: "a.docx", fileURL: file("docx"), fileSize: 2, width: 0, height: 0)
        let pdf = Photo(filename: "b.pdf", fileURL: file("pdf"), fileSize: 2, width: 0, height: 0)
        let filter = FilterState(mediaKind: .document, documentFormat: .word)
        let restored = try JSONDecoder().decode(FilterState.self, from: JSONEncoder().encode(filter))
        let photos = [word, pdf]
        let smart = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false,
            filterInTrash: false, smartFolderFilter: restored)
        #expect(smart.map(\.id) == [word.id])
        #expect(PhotoStats.smartFolderCount(photos, smartFolderFilter: restored) == smart.count)
        let direct = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false,
            filterInTrash: false, selectedMediaKind: .document, selectedDocumentFormat: .pdf)
        #expect(direct.map(\.id) == [pdf.id])
    }

    @Test func materialSizeRangesUseExclusiveUpperBoundsAndMatchSmartFolders() throws {
        #expect(MaterialSizeRange.under1MB.contains(999_999))
        #expect(!MaterialSizeRange.under1MB.contains(1_000_000))
        #expect(MaterialSizeRange.from1To10MB.contains(1_000_000))
        #expect(!MaterialSizeRange.from1To10MB.contains(10_000_000))
        #expect(MaterialSizeRange.from10To100MB.contains(10_000_000))
        #expect(MaterialSizeRange.atLeast100MB.contains(100_000_000))
        #expect(!MaterialSizeRange.under1MB.contains(-1))
        let small = makePhoto(fileSize: 999_999)
        let medium = makePhoto(fileSize: 1_000_000)
        let filter = FilterState(sizeRange: .from1To10MB)
        let restored = try JSONDecoder().decode(FilterState.self, from: JSONEncoder().encode(filter))
        let photos = [small, medium]
        let result = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false,
            filterInTrash: false, smartFolderFilter: restored)
        #expect(result.map(\.id) == [medium.id])
        #expect(PhotoStats.smartFolderCount(photos, smartFolderFilter: restored) == result.count)
        let direct = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false,
            filterInTrash: false, selectedSizeRange: .under1MB)
        #expect(direct.map(\.id) == [small.id])
    }

    @Test func combinedFiltersMatchAnyWithinGroupAndAllAcrossGroups() {
        let projectA = makeFolder(), projectB = makeFolder(), projectC = makeFolder()
        let tagA = makeTag(), tagB = makeTag()
        let first = makePhoto(rating: 5); first.tags.append(tagA); first.colorLabel = "red"
        let second = makePhoto(rating: 4); second.tags.append(tagB); second.colorLabel = "red"
        let wrongRating = makePhoto(rating: 3); wrongRating.tags.append(tagA); wrongRating.colorLabel = "red"
        let wrongProject = makePhoto(rating: 5); wrongProject.tags.append(tagB); wrongProject.colorLabel = "red"
        let wrongColor = makePhoto(rating: 5); wrongColor.tags.append(tagA); wrongColor.colorLabel = "blue"
        let photos = [first, second, wrongRating, wrongProject, wrongColor]
        let memberships = [first.id: Set([projectA.id]), second.id: Set([projectB.id]), wrongRating.id: Set([projectA.id]), wrongProject.id: Set([projectC.id]), wrongColor.id: Set([projectB.id])]
        let actual = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false,
            filterInTrash: false, selectedFolderIDs: [projectA.id, projectB.id], selectedTagIDs: [tagA.id, tagB.id],
            minRating: 4, selectedMediaKind: .image, selectedColorLabel: "red", albumIDsByPhotoID: memberships)
        #expect(Set(actual.map(\.id)) == Set([first.id, second.id]))
    }

    @Test func mediaAndColorAgreeForSmartFoldersAndCounts() {
        let red = makePhoto(); red.colorLabel = "red"
        let unlabelled = makePhoto()
        let filter = FilterState(mediaKind: .image, colorLabel: "red")
        let photos = [red, unlabelled]
        let result = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false,
            filterInTrash: false, smartFolderFilter: filter)
        #expect(result.map(\.id) == [red.id])
        #expect(PhotoStats.smartFolderCount(photos, smartFolderFilter: filter) == result.count)
        let direct = PhotoStats.filtered(photos, folder: nil, tag: nil, searchText: "", sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false, filterRecent7Days: false, filterLargeFiles: false,
            filterInTrash: false, selectedMediaKind: .image, selectedColorLabel: "none")
        #expect(direct.map(\.id) == [unlabelled.id])
    }

    // MARK: - folderFilter (5)

    @Test func folderFilterEmptyIDsReturnsEmpty() {
        // 短路在 PhotoStats.filtered() 层级（!ids.isEmpty 才调 helper）
        // helper 本身：ids=[] 时 `ids.contains(fid)` 永远 false → 返回空
        // 这是正确的"无 id 命中任何 photo"行为
        let photos = [makePhoto()]
        #expect(PhotoStats.folderFilter(photos, ids: []).isEmpty)
    }

    @Test func folderFilterKeepsMatchingID() {
        let folder = makeFolder()
        let p1 = makePhoto()
        p1.folder = folder
        let p2 = makePhoto()
        let result = PhotoStats.folderFilter([p1, p2], ids: [folder.id])
        #expect(result.count == 1)
        #expect(result[0].id == p1.id)
    }

    @Test func folderFilterORSemantics() {
        let f1 = makeFolder()
        let f2 = makeFolder()
        let p1 = makePhoto(); p1.folder = f1
        let p2 = makePhoto(); p2.folder = f2
        let p3 = makePhoto()  // 无 folder
        let result = PhotoStats.folderFilter([p1, p2, p3], ids: [f1.id, f2.id])
        #expect(result.count == 2)
    }

    @Test func folderFilterDropsUnfiled() {
        // folder == nil 的照片不在任何 folder id 集合内 → 排除
        let folder = makeFolder()
        let unfiled = makePhoto()  // folder=nil
        let filed = makePhoto()
        filed.folder = folder
        let result = PhotoStats.folderFilter([unfiled, filed], ids: [folder.id])
        #expect(result.count == 1)
        #expect(result[0].id == filed.id)
    }

    @Test func folderFilterEmptySetOfIDsDropsUnfiled() {
        // ids=[某个 folder] 但 photo 全无 folder → 空
        let folder = makeFolder()
        let unfiled1 = makePhoto()
        let unfiled2 = makePhoto()
        let result = PhotoStats.folderFilter([unfiled1, unfiled2], ids: [folder.id])
        #expect(result.isEmpty)
    }

    // MARK: - tagFilter (5)

    @Test func tagFilterEmptyIDsReturnsEmpty() {
        // helper 本身：ids=[] 时 `ids.contains(anyTag.id)` 永远 false → 返回空
        let photos = [makePhoto()]
        #expect(PhotoStats.tagFilter(photos, ids: []).isEmpty)
    }

    @Test func tagFilterKeepsPhotosWithAnyMatchingTag() {
        let tag = makeTag()
        let p1 = makePhoto()
        p1.tags.append(tag)
        let p2 = makePhoto()
        let result = PhotoStats.tagFilter([p1, p2], ids: [tag.id])
        #expect(result.count == 1)
        #expect(result[0].id == p1.id)
    }

    @Test func tagFilterDropsPhotosWithNoTags() {
        // 无 tag 的照片不命中任何 tag id → 排除
        let tag = makeTag()
        let untagged = makePhoto()  // tags=[]
        let tagged = makePhoto()
        tagged.tags.append(tag)
        let result = PhotoStats.tagFilter([untagged, tagged], ids: [tag.id])
        #expect(result.count == 1)
    }

    @Test func tagFilterMultipleTagsPerPhoto() {
        // photo 有 [A, B]，ids=[A] → 命中（A 是 ids 之一）
        let tagA = makeTag()
        let tagB = makeTag()
        let p = makePhoto()
        p.tags.append(tagA)
        p.tags.append(tagB)
        let result = PhotoStats.tagFilter([p], ids: [tagA.id])
        #expect(result.count == 1)
    }

    @Test func tagFilterIsOrNotAnd() {
        // OR 验证：photo 有 [A]，ids=[A, B] → 命中（A 在 ids 内即过）
        let tagA = makeTag()
        let tagB = makeTag()
        let p = makePhoto()
        p.tags.append(tagA)  // 只加 A
        let result = PhotoStats.tagFilter([p], ids: [tagA.id, tagB.id])
        #expect(result.count == 1)  // OR 语义：A 命中即过
    }

    // MARK: - shapeFilter (5)

    @Test func shapeFilterEmptyShapesReturnsEmpty() {
        // helper 本身：shapes=[] 时 `shapes.contains(anyShape)` 永远 false → 返回空
        let p1 = makePhoto(width: 1920, height: 1080)
        let p2 = makePhoto(width: 1080, height: 1920)
        #expect(PhotoStats.shapeFilter([p1, p2], shapes: []).isEmpty)
    }

    @Test func shapeFilterKeepsLandscape() {
        let p = makePhoto(width: 1920, height: 1080)
        let result = PhotoStats.shapeFilter([p], shapes: [.landscape])
        #expect(result.count == 1)
    }

    @Test func shapeFilterKeepsPortrait() {
        let p = makePhoto(width: 1080, height: 1920)
        let result = PhotoStats.shapeFilter([p], shapes: [.portrait])
        #expect(result.count == 1)
    }

    @Test func shapeFilterKeepsSquare() {
        // 1000×1000 + .square → 命中
        let p = makePhoto(width: 1000, height: 1000)
        let result = PhotoStats.shapeFilter([p], shapes: [.square])
        #expect(result.count == 1)
    }

    @Test func shapeFilterMultiShape() {
        // OR 验证：[.landscape, .square] → 两种都过
        let landscape = makePhoto(width: 1920, height: 1080)
        let portrait = makePhoto(width: 1080, height: 1920)
        let square = makePhoto(width: 1000, height: 1000)
        let result = PhotoStats.shapeFilter(
            [landscape, portrait, square],
            shapes: [.landscape, .square]
        )
        #expect(result.count == 2)  // portrait 排除
    }

    // MARK: - ratingFilter (5)

    @Test func ratingFilterZeroIsNoOp() {
        // minRating=0 → 全部保留（不过滤）
        let p1 = makePhoto(rating: 0)
        let p2 = makePhoto(rating: 5)
        #expect(PhotoStats.ratingFilter([p1, p2], minRating: 0).count == 2)
    }

    @Test func ratingFilterKeepsAboveOrEqual() {
        // ≥N 含 N
        let p1 = makePhoto(rating: 3)
        let p2 = makePhoto(rating: 4)
        let p3 = makePhoto(rating: 5)
        let result = PhotoStats.ratingFilter([p1, p2, p3], minRating: 4)
        #expect(result.count == 2)  // p1=3 排除
    }

    @Test func ratingFilterDropsBelow() {
        // photo.rating=2, min=3 → 排除
        let low = makePhoto(rating: 2)
        let high = makePhoto(rating: 4)
        let result = PhotoStats.ratingFilter([low, high], minRating: 3)
        #expect(result.count == 1)
        #expect(result[0].id == high.id)
    }

    @Test func ratingFilterBoundary() {
        // 边界：photo.rating=3, min=3 → 命中（≥ 含 =）
        let p = makePhoto(rating: 3)
        let result = PhotoStats.ratingFilter([p], minRating: 3)
        #expect(result.count == 1)
    }

    @Test func ratingFilterTopScore() {
        // 5 颗 + min=5 → 命中
        let five = makePhoto(rating: 5)
        let four = makePhoto(rating: 4)
        let result = PhotoStats.ratingFilter([five, four], minRating: 5)
        #expect(result.count == 1)
        #expect(result[0].id == five.id)
    }

    // MARK: - filtered: single-pass composition stays equivalent to AND chaining

    @Test func filteredCombinesDimensionsWithAnd() {
        let folder = makeFolder()
        let tag = makeTag()
        let match = makePhoto(rating: 5)
        match.folder = folder
        match.tags.append(tag)
        let wrongRating = makePhoto(rating: 1)
        wrongRating.folder = folder
        wrongRating.tags.append(tag)
        let wrongTag = makePhoto(rating: 5)
        wrongTag.folder = folder

        let result = PhotoStats.filtered(
            [match, wrongRating, wrongTag],
            folder: folder,
            tag: tag,
            searchText: "",
            sortOption: .filenameAsc,
            filterUnfiled: false,
            filterDuplicates: false,
            filterRecent7Days: false,
            filterLargeFiles: false,
            filterInTrash: false,
            minRating: 4
        )
        #expect(result.count == 1)
        #expect(result.first?.id == match.id)
    }

    @Test func filteredExcludesTrashedOutsideTheRecycleBin() {
        let active = makePhoto()
        let trashed = makePhoto()
        trashed.trashedAt = Date()

        let library = PhotoStats.filtered(
            [active, trashed], folder: nil, tag: nil, searchText: "",
            sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false,
            filterRecent7Days: false, filterLargeFiles: false, filterInTrash: false
        )
        #expect(library.count == 1)
        #expect(library.first?.id == active.id)

        let recycleBin = PhotoStats.filtered(
            [active, trashed], folder: nil, tag: nil, searchText: "",
            sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false,
            filterRecent7Days: false, filterLargeFiles: false, filterInTrash: true
        )
        #expect(recycleBin.count == 1)
        #expect(recycleBin.first?.id == trashed.id)
    }

    @Test func filteredDuplicateCountsAreScopedToTheFilteredCandidateSet() {
        let first = makePhoto()
        let second = makePhoto()
        first.fileHash = "shared-hash"
        second.fileHash = "shared-hash"
        let unique = makePhoto()
        unique.fileHash = "unique-hash"

        let result = PhotoStats.filtered(
            [first, second, unique], folder: nil, tag: nil, searchText: "",
            sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: true,
            filterRecent7Days: false, filterLargeFiles: false, filterInTrash: false
        )
        #expect(Set(result.map(\.id)) == Set([first.id, second.id]))
    }

    @Test func filteredLargeFileDimensionUsesStrictThreshold() {
        let large = makePhoto(fileSize: 6_000_000)
        let boundary = makePhoto(fileSize: 5_000_000)

        let result = PhotoStats.filtered(
            [large, boundary], folder: nil, tag: nil, searchText: "",
            sortOption: .filenameAsc,
            filterUnfiled: false, filterDuplicates: false,
            filterRecent7Days: false, filterLargeFiles: true, filterInTrash: false
        )
        #expect(result.count == 1)
        #expect(result.first?.id == large.id)
    }

    // MARK: - helpers

    private func makePhoto(
        width: Int = 1000,
        height: Int = 1000,
        rating: Int = 0,
        fileSize: Int64 = 0
    ) -> Photo {
        let p = Photo(
            filename: "t.jpg",
            fileURL: URL(fileURLWithPath: "/tmp/PhotoStatsFilterTest_\(UUID().uuidString).jpg"),
            fileSize: fileSize,
            width: width,
            height: height
        )
        p.rating = rating
        return p
    }

    private func makeFolder() -> Folder {
        Folder(name: "test_folder_\(UUID().uuidString)")
    }

    private func makeTag() -> ImageGallery.Tag {
        ImageGallery.Tag(name: "test_tag_\(UUID().uuidString)", colorHex: "#5B8FF9")
    }

    // MARK: - V6.59 (audit P2.1): smartFolderCount lazy

    @Test func smartFolderCount_emptyFilter_returnsAll() {
        // V6.59: smartFolderFilter.isActive=false → count == photos.count (短路)
        let photos = (0..<100).map { _ in makePhoto() }
        let count = PhotoStats.smartFolderCount(photos, smartFolderFilter: .empty)
        #expect(count == 100)
    }

    @Test func smartFolderCount_activeFilter_excludesTrashed() {
        // V6.59: matchesSmartFolderFilter 默认排除 isInTrash
        // 5 photos: photos[0] trashed + rating=5, others rating=5
        // filter: rating>=4 (让 isActive=true) — 4 non-trashed 命中, 1 trashed 排除
        let photos = (0..<5).map { _ in makePhoto(rating: 5) }
        photos[0].trashedAt = Date()  // trashed
        let filter = FilterState(folders: [], tags: [], shapes: [], minRating: 4)
        let count = PhotoStats.smartFolderCount(photos, smartFolderFilter: filter)
        #expect(count == 4, "5 photos 总, 1 trashed, filter rating>=4 → 4 命中")
    }

    @Test func smartFolderCount_shapeFilter_appliesOnlyShape() {
        // V6.59: 4 维 AND, 但 shapes 过滤独立工作
        let p1 = makePhoto(width: 4000, height: 3000)  // landscape
        let p2 = makePhoto(width: 3000, height: 4000)  // portrait
        let p3 = makePhoto(width: 1000, height: 1000)  // square
        let filter = FilterState(folders: [], tags: [], shapes: [.landscape], minRating: 0)
        let count = PhotoStats.smartFolderCount([p1, p2, p3], smartFolderFilter: filter)
        #expect(count == 1)
    }

    @Test func smartFolderCount_ratingFilter_appliesOnlyMinRating() {
        let p1 = makePhoto(rating: 3)
        let p2 = makePhoto(rating: 5)
        let p3 = makePhoto(rating: 0)
        let filter = FilterState(folders: [], tags: [], shapes: [], minRating: 4)
        let count = PhotoStats.smartFolderCount([p1, p2, p3], smartFolderFilter: filter)
        #expect(count == 1, "rating >= 4 应该是 p2")
    }

}

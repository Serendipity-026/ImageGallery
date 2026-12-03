//
//  FilterStateTests.swift
//  ImageGalleryTests
//
//  V4.36.x: 4 维筛选状态单元测试
//  - isActive / activeCount 计算属性
//  - remove(.folder/tag/shape/rating) 单 chip 删除
//  - removeAll 清空
//  - Equatable + Hashable
//

import Testing
import Foundation
@testable import ImageGallery

struct FilterStateTests {

    @Test func missingProjectAndTagSelectionsRemainIndividuallyRemovable() {
        let liveProject = UUID(), missingProject = UUID(), liveTag = UUID(), missingTag = UUID()
        var filter = FilterState(folders: [liveProject, missingProject], tags: [liveTag, missingTag])
        #expect(filter.missingProjectIDs(available: [liveProject]) == [missingProject])
        #expect(filter.missingTagIDs(available: [liveTag]) == [missingTag])
        filter.remove(.folder(missingProject))
        filter.remove(.tag(missingTag))
        #expect(filter.folders == [liveProject] && filter.tags == [liveTag])
        #expect(filter.missingProjectIDs(available: [liveProject]).isEmpty)
        #expect(filter.missingTagIDs(available: [liveTag]).isEmpty)
    }

    @Test func unratedAndMinimumRatingAreMutuallyExclusiveAndPersisted() throws {
        var filter = FilterState(minRating: 4)
        filter.setUnratedOnly()
        #expect(filter.unratedOnly && filter.minRating == 0 && filter.activeCount == 1)
        #expect(try JSONDecoder().decode(FilterState.self, from: JSONEncoder().encode(filter)) == filter)
        filter.setRatingFilter(minimum: 3)
        #expect(!filter.unratedOnly && filter.minRating == 3)
        filter.setUnratedOnly()
        filter.remove(.rating)
        #expect(!filter.isActive)
        let old = try JSONDecoder().decode(FilterState.self, from: Data("{\"minRating\":4}".utf8))
        #expect(!old.unratedOnly && old.minRating == 4)
    }

    @Test func multipleDocumentFormatsRoundTripAndRemoveIndividually() throws {
        var filter = FilterState(mediaKind: .document, documentFormat: .pdf)
        filter.documentFormats.insert(.word)
        #expect(filter.documentFormats == [.pdf, .word])
        #expect(try JSONDecoder().decode(FilterState.self, from: JSONEncoder().encode(filter)) == filter)
        filter.remove(.documentFormatOption(.pdf))
        #expect(filter.documentFormats == [.word])
        let previous = try JSONDecoder().decode(FilterState.self, from: Data("{\"mediaKinds\":[\"document\"],\"documentFormat\":\"markdown\"}".utf8))
        #expect(previous.documentFormats == [.markdown])
        filter.setMediaKind(.video)
        #expect(filter.documentFormats.isEmpty)
    }

    @Test func multipleColorLabelsRoundTripAndReadPreviousSingleValue() throws {
        var filter = FilterState(colorLabel: "red")
        filter.colorLabels.insert("none")
        #expect(filter.activeCount == 2)
        #expect(try JSONDecoder().decode(FilterState.self, from: JSONEncoder().encode(filter)) == filter)
        filter.remove(.colorLabelOption("red"))
        #expect(filter.colorLabels == ["none"])
        let legacy = try JSONDecoder().decode(FilterState.self, from: Data("{\"colorLabel\":\"blue\"}".utf8))
        #expect(legacy.colorLabels == ["blue"])
    }

    @Test func multipleMediaKindsRoundTripAndReadPreviousSingleValue() throws {
        var filter = FilterState(mediaKind: .image)
        filter.setMediaKindOption(.video, selected: true)
        #expect(filter.mediaKinds == [.image, .video])
        #expect(filter.activeCount == 2)
        #expect(try JSONDecoder().decode(FilterState.self, from: JSONEncoder().encode(filter)) == filter)
        filter.remove(.mediaKindOption(.image))
        #expect(filter.mediaKinds == [.video])
        let legacy = try JSONDecoder().decode(FilterState.self, from: Data("{\"mediaKind\":\"document\",\"documentFormat\":\"pdf\"}".utf8))
        #expect(legacy.mediaKinds == [.document] && legacy.documentFormat == .pdf)
        var documents = legacy
        documents.setMediaKindOption(.image, selected: true)
        #expect(documents.mediaKinds == [.document, .image] && documents.documentFormat == .pdf)
        documents.setMediaKindOption(.document, selected: false)
        #expect(documents.mediaKinds == [.image] && documents.documentFormat == nil)
    }

    @Test func importDateBoundsIncludeWholeDayAcrossDaylightSavingAndRoundTrip() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        let day = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 8, hour: 12)))
        var filter = FilterState()
        filter.setImportedFromDay(day, calendar: calendar)
        filter.setImportedThroughDay(day, calendar: calendar)
        let start = try #require(filter.importedFrom)
        let end = try #require(filter.importedBefore)
        #expect(end.timeIntervalSince(start) == 23 * 3600)
        #expect(filter.matchesImportDate(start))
        #expect(filter.matchesImportDate(end.addingTimeInterval(-1)))
        #expect(!filter.matchesImportDate(end))
        #expect(!filter.matchesImportDate(start.addingTimeInterval(-1)))
        #expect(try JSONDecoder().decode(FilterState.self, from: JSONEncoder().encode(filter)) == filter)
        filter.remove(.importDate)
        #expect(!filter.isActive)
    }

    @Test func importDateChangesKeepBoundsOrdered() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
        let first = Date(timeIntervalSince1970: 1_800_000_000)
        let later = first.addingTimeInterval(86400 * 5)
        var filter = FilterState()
        filter.setImportedThroughDay(first, calendar: calendar)
        filter.setImportedFromDay(later, calendar: calendar)
        let firstEnd = try #require(filter.importedBefore)
        let firstStart = try #require(filter.importedFrom)
        #expect(firstEnd > firstStart)
        filter.setImportedThroughDay(first, calendar: calendar)
        let secondEnd = try #require(filter.importedBefore)
        let secondStart = try #require(filter.importedFrom)
        #expect(secondEnd > secondStart)
    }

    @Test func changingMediaKindClearsIncompatibleDocumentFormat() {
        var state = FilterState(mediaKind: .document, documentFormat: .word)
        state.setMediaKind(.image)
        #expect(state.mediaKind == .image)
        #expect(state.documentFormat == nil)
        state.setMediaKind(.document)
        state.documentFormat = .pdf
        state.remove(.documentFormat)
        #expect(state.mediaKind == .document && state.documentFormat == nil)
        state.documentFormat = .markdown
        state.remove(.mediaKind)
        #expect(state.mediaKind == nil && state.documentFormat == nil)
    }

    @Test func projectFilterOptionsDisambiguatePathsAndHandleCycles() {
        let parent = Folder(name: "旅行")
        let child = Folder(name: "素材"); child.parentID = parent.id
        let other = Folder(name: "素材")
        let result = FilterProjectOptions.matches([other, child, parent], query: "旅行")
        #expect(result.count == 2)
        #expect(result.first(where: { $0.folder.id == child.id })?.parentPath == "旅行")
        #expect(FilterProjectOptions.matches([other, child, parent], query: "素材").count == 2)
        parent.parentID = child.id
        #expect(FilterProjectOptions.matches([parent, child], query: "").count == 2)
    }

    @Test func mediaDimensionsRoundTripAndClearIndependently() throws {
        var state = FilterState(minRating: 3, mediaKind: .document, colorLabel: "none")
        let decoded = try JSONDecoder().decode(FilterState.self, from: JSONEncoder().encode(state))
        #expect(decoded == state)
        #expect(state.activeCount == 3)
        state.remove(.mediaKind)
        #expect(state.mediaKind == nil && state.colorLabel == "none" && state.minRating == 3)
        state.remove(.colorLabel)
        #expect(state.colorLabel == nil && state.minRating == 3)
    }

    // MARK: - empty 状态

    @Test func emptyIsNotActive() {
        #expect(FilterState.empty.isActive == false)
    }

    @Test func emptyActiveCountIsZero() {
        #expect(FilterState.empty.activeCount == 0)
    }

    // MARK: - 添加维度激活

    @Test func addingFolderActivatesAndIncrementsCount() {
        var s = FilterState.empty
        s.folders.insert(UUID())
        #expect(s.isActive)
        #expect(s.activeCount == 1)
    }

    @Test func addingMultipleFoldersAccumulates() {
        var s = FilterState.empty
        s.folders.insert(UUID())
        s.folders.insert(UUID())
        #expect(s.activeCount == 2)
    }

    @Test func minRatingActivatesAsSingleChip() {
        var s = FilterState.empty
        s.minRating = 3
        #expect(s.isActive)
        #expect(s.activeCount == 1)
    }

    @Test func minRatingZeroIsNotActive() {
        var s = FilterState.empty
        s.minRating = 0
        #expect(!s.isActive)
    }

    @Test func legacyFilterDataDecodesWithoutFavoriteKey() throws {
        let data = Data("{\"folders\":[],\"tags\":[],\"shapes\":[],\"minRating\":5}".utf8)
        let state = try JSONDecoder().decode(FilterState.self, from: data)
        #expect(state.minRating == 5)
        #expect(state.tagMatchMode == .any)
    }

    @Test func legacyFavoriteFilterIsIgnoredOnDecode() throws {
        let data = Data("{\"folders\":[],\"tags\":[],\"shapes\":[],\"minRating\":3,\"favoritesOnly\":true}".utf8)
        let state = try JSONDecoder().decode(FilterState.self, from: data)
        #expect(state.minRating == 3)
    }

    // MARK: - remove 维度

    @Test func removeFolderDeactivates() {
        var s = FilterState.empty
        let id = UUID()
        s.folders.insert(id)
        s.remove(.folder(id))
        #expect(!s.isActive)
        #expect(s.folders.isEmpty)
    }

    @Test func removeTag() {
        var s = FilterState.empty
        let id = UUID()
        s.tags.insert(id)
        s.remove(.tag(id))
        #expect(s.tags.isEmpty)
    }

    @Test func removeShape() {
        var s = FilterState.empty
        s.shapes.insert(.landscape)
        s.remove(.shape(.landscape))
        #expect(s.shapes.isEmpty)
    }

    @Test func removeRatingResetsToZero() {
        var s = FilterState.empty
        s.minRating = 4
        s.remove(.rating)
        #expect(s.minRating == 0)
    }

    // MARK: - removeAll

    @Test func removeAllClearsEverything() {
        var s = FilterState(
            folders: [UUID(), UUID()],
            tags: [UUID()],
            shapes: [.landscape, .square],
            minRating: 3
        )
        s.removeAll()
        #expect(s == .empty)
    }

    // MARK: - 混合计数

    @Test func mixedDimensionsCountCorrectly() {
        // 2 folders + 3 tags + 1 shape + rating=5 → 7
        let s = FilterState(
            folders: [UUID(), UUID()],
            tags: [UUID(), UUID(), UUID()],
            shapes: [.portrait],
            minRating: 5
        )
        #expect(s.activeCount == 7)
    }

    // MARK: - Equatable + Hashable

    @Test func equalityHolds() {
        let a = FilterState(folders: [UUID()], minRating: 3)
        let b = FilterState(folders: a.folders, minRating: 3)
        #expect(a == b)
    }

    @Test func inequalityOnDifferentRating() {
        let a = FilterState(minRating: 3)
        let b = FilterState(minRating: 4)
        #expect(a != b)
    }

    @Test func hashableIntoSet() {
        let s1 = FilterState(minRating: 3)
        let s2 = FilterState(minRating: 3)
        let set: Set<FilterState> = [s1, s2]
        #expect(set.count == 1)  // hash collision: 相等
    }
}

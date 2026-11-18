//
//  DomainModelTests.swift
//  ImageGalleryTests
//
//  V6.144 (R-19 P2-7: Domain/ 0% 测试补): Photo model computed properties + init defaults 边界
//  范围: Photo 7 @Test funcs (V6.144 范围):
//    - isFavoriteComputed 由独立收藏状态决定，不跟随评分
//    - isInTrash trashedAt nil → false
//    - isInTrash trashedAt non-nil → true
//    - isUnsupportedFormat 已知扩展名 (jpg/png/heic) → false (V6.95.36)
//    - isUnsupportedFormat 视频扩展名 (mov/mp4) → true；RAW 已纳入白名单 → false
//    - init defaults: isFavorite=false / isFavoriteComputed=false / isInTrash=false /
//                     note="" / rating=0 / sortOrder > 0
//  Color(hex:) 6/8/畸形/带 # 解析 (V6.10) 由 TagTests.swift 已覆盖 19 funcs (V6.95.1 加)
//  TagColors preset 由 TagTests 已覆盖 4 funcs
//  Tag model 关系 (Photo.tags) 需 ModelContext, 集成测试在 ImageGalleryUITests
//  0 source 改动, 纯测试 file 新增. Domain 4 file (Photo/Tag/SmartFolder/Folder) 358 LOC
//  V6.140 范式一致: @Suite struct XxxTests { @Test func ...() } + import Testing + @testable import ImageGallery
//  不需 @MainActor / @Suite(.serialized) — 纯 model, 无 UserDefaults / SwiftData context
//  Photo init 不需 ModelContainer (init 不触发 SwiftData persistent 路径, computed 也不存 DB)
//

import Testing
import Foundation
@testable import ImageGallery

@Suite
struct DomainModelTests {

    // MARK: - Photo.isFavoriteComputed

    @Test func photoIsFavoriteComputed_doesNotFollowRating() {
        // 评分与收藏是两个独立维度；五星并不自动成为收藏。
        let photo0 = makePhoto(rating: 0)
        #expect(photo0.isFavoriteComputed == false)
        let photo3 = makePhoto(rating: 3)
        #expect(photo3.isFavoriteComputed == false)
        let photo4 = makePhoto(rating: 4)
        #expect(photo4.isFavoriteComputed == false)
        let photo5 = makePhoto(rating: 5)
        #expect(photo5.isFavoriteComputed == false)

        photo5.isFavorite = true
        #expect(photo5.isFavoriteComputed == true)
    }

    // MARK: - Photo.isInTrash (V3.6 convenience: trashedAt != nil)

    @Test func photoIsInTrash_trashedAtNil_isFalse() {
        // 新建 photo: trashedAt 默认 nil, 在图库
        let photo = makePhoto()
        #expect(photo.isInTrash == false)
    }

    @Test func photoIsInTrash_trashedAtNonNil_isTrue() {
        // 手动设 trashedAt: 在回收站
        let photo = makePhoto()
        photo.trashedAt = Date()
        #expect(photo.isInTrash == true)
    }

    // MARK: - Photo.isUnsupportedFormat (V6.95.36 批 3 P3-2)

    @Test func photoIsUnsupportedFormat_knownImageExtension_isFalse() {
        // ImportViewModel.supportedImageExtensions = {jpg, jpeg, png, heic, heif, tiff, tif, gif, bmp, webp}
        // fileURL 扩展名在 set 内 → 不算 unsupported
        let jpgPhoto = makePhoto(filename: "test.jpg")
        #expect(jpgPhoto.isUnsupportedFormat == false)
        let pngPhoto = makePhoto(filename: "test.png")
        #expect(pngPhoto.isUnsupportedFormat == false)
        // V6.95.36: lowercase 比较, 大写扩展名也支持
        let heicPhoto = makePhoto(filename: "test.HEIC")
        #expect(heicPhoto.isUnsupportedFormat == false)
    }

    @Test func photoIsUnsupportedFormat_videoExtension_isTrue() {
        // 视频 (.mov/.mp4) 视为 unsupported。
        let movPhoto = makePhoto(filename: "test.mov")
        #expect(movPhoto.isUnsupportedFormat == true)
        let mp4Photo = makePhoto(filename: "test.mp4")
        #expect(mp4Photo.isUnsupportedFormat == true)
    }

    @Test func photoIsUnsupportedFormat_rawExtension_isFalse() {
        // RAW (.arw/.cr2/.nef/.dng) 已纳入导入白名单，不再视为 unsupported。
        let rawPhoto = makePhoto(filename: "test.arw")
        #expect(rawPhoto.isUnsupportedFormat == false)
        let cr2Photo = makePhoto(filename: "test.cr2")
        #expect(cr2Photo.isUnsupportedFormat == false)
    }

    // MARK: - Photo init defaults (V6.75 + V3.5.D + V4.36.x)

    @Test func photoInit_defaultsMatchDesign() {
        // V6.75: 删 self.isFavorite = false (stored 字段默认值已是 false, SwiftData @Model default)
        // V3.5.D: sortOrder = Int(Date().timeIntervalSince1970) — 新照片用时间戳避免和老照片 0 冲突
        // V4.36.x: rating 默认 0 (未评分)
        // init 后: isFavoriteComputed==false, isInTrash==false, rating==0, sortOrder>0
        let photo = makePhoto()
        #expect(photo.isFavorite == false, "V6.75: stored isFavorite default false")
        #expect(photo.isFavoriteComputed == false, "V6.75: computed isFavoriteComputed default false")
        #expect(photo.isInTrash == false, "trashedAt 默认 nil")
        #expect(photo.note == "", "note 默认空字符串")
        #expect(photo.rating == 0, "V4.36.x: rating 默认 0 (未评分)")
        #expect(photo.sortOrder > 0, "V3.5.D: sortOrder 用时间戳, 新照片应 > 0")
    }

    // MARK: - Helpers

    /// 建 1 个 Photo 实例用于测试 — init 不需 ModelContainer (Photo @Model init 不触发 SwiftData persistent 路径)
    /// computed properties (isFavoriteComputed / isInTrash / isUnsupportedFormat) 也不存 DB
    private func makePhoto(filename: String = "test.jpg", rating: Int = 0) -> Photo {
        let url = URL(fileURLWithPath: "/tmp/\(filename)")
        let photo = Photo(
            filename: filename,
            fileURL: url,
            fileSize: 1024,
            width: 100,
            height: 100
        )
        photo.rating = rating
        return photo
    }
}

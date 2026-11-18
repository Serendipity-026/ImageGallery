//
//  PhotoIsFavoriteComputedTests.swift
//  ImageGalleryTests
//
//  收藏与评分为独立的照片属性；isFavoriteComputed 保留为兼容调用入口。
//

import Testing
import Foundation
import SwiftData
@testable import ImageGallery

@MainActor
@Suite(.serialized)
struct PhotoIsFavoriteComputedTests {

    @Test func newPhotoIsNotFavoriteByDefault() {
        let photo = makePhoto()

        #expect(photo.rating == 0)
        #expect(photo.isFavorite == false)
        #expect(photo.isFavoriteComputed == false)
    }

    @Test func changingRatingDoesNotChangeFavoriteState() {
        let photo = makePhoto()

        for rating in 0...5 {
            photo.rating = rating
            #expect(photo.isFavoriteComputed == false, "rating \(rating) 不应改变收藏状态")
        }

        photo.isFavorite = true
        photo.rating = 0
        #expect(photo.isFavoriteComputed == true)
        photo.rating = 5
        #expect(photo.isFavoriteComputed == true)
    }

    @Test func changingFavoriteDoesNotChangeRating() {
        let photo = makePhoto(rating: 4)

        photo.isFavorite = true
        #expect(photo.isFavoriteComputed == true)
        #expect(photo.rating == 4)

        photo.isFavorite = false
        #expect(photo.isFavoriteComputed == false)
        #expect(photo.rating == 4)
    }

    @Test func v2VersionIdentifierIsValid() {
        #expect(ImageGallerySchemaV2.versionIdentifier == Schema.Version(2, 0, 0))
    }

    @Test func v2ModelsCountIsFour() {
        #expect(ImageGallerySchemaV2.models.count == 4)
    }

    @Test func migrationPlanSchemaOrderAscending() {
        let schemas = ImageGalleryMigrationPlan.schemas
        #expect(schemas.count == 5)
        #expect(schemas[0] == ImageGallerySchemaV1.self)
        #expect(schemas[1] == ImageGallerySchemaV2.self)
        #expect(schemas[2] == ImageGallerySchemaV3.self)
        #expect(schemas[3] == ImageGallerySchemaV4.self)
        #expect(schemas[4] == ImageGalleryCurrentSchema.self)
    }

    @Test func migrationPlanStagesLightweightOnly() {
        #expect(ImageGalleryMigrationPlan.stages.count == 4)
    }

    private func makePhoto(rating: Int = 0) -> Photo {
        let photo = Photo(
            filename: "test.jpg",
            fileURL: URL(fileURLWithPath: "/tmp/test.jpg"),
            fileSize: 0,
            width: 100,
            height: 100
        )
        photo.rating = rating
        return photo
    }
}

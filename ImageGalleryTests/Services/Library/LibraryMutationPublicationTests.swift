import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
@Suite("Library mutation publication", .serialized)
struct LibraryMutationPublicationTests {
    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: Photo.self, PhotoMetadata.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    private func insertPhoto(in container: ModelContainer, name: String = "a.jpg") throws -> Photo {
        let photo = Photo(filename: name, fileURL: URL(fileURLWithPath: "/tmp/pub_" + UUID().uuidString + "_" + name), fileSize: 1, width: 10, height: 10)
        container.mainContext.insert(photo)
        try container.mainContext.save()
        return photo
    }

    @Test func transactionPublishesCommittedFieldsToObserverContexts() throws {
        let container = try makeContainer()
        let writer = ModelContext(container)
        let photo = try insertPhoto(in: container)
        let writerPhoto = try #require(try writer.fetch(FetchDescriptor<Photo>()).first)

        let observerContext = ModelContext(container)
        let observerPhoto = try #require(try observerContext.fetch(FetchDescriptor<Photo>()).first)
        var published = false
        let token = LibraryMutationPublication.observe(observerContext, didPublish: { published = true })

        let transaction = LibraryMutationPublication.Transaction(photos: [writerPhoto])
        writerPhoto.rating = 4
        writerPhoto.note = "changed"
        try writer.save()
        transaction.publish(photos: [writerPhoto], in: container)

        withExtendedLifetime(token) {
            #expect(published)
            #expect(observerPhoto.rating == 4)
            #expect(observerPhoto.note == "changed")
            #expect(photo.id == writerPhoto.id)
        }
    }

    @Test func publishPurgeNotifiesOnlyObserversOfTheSameContainer() throws {
        let containerA = try makeContainer()
        let containerB = try makeContainer()
        let photoA = try insertPhoto(in: containerA)
        let purge = LibraryMutationPublication.Purge(photos: [photoA])

        var notifiedA = 0
        var notifiedB = 0
        let contextA = ModelContext(containerA)
        let contextB = ModelContext(containerB)
        let tokenA = LibraryMutationPublication.observe(contextA) { _ in notifiedA += 1 }
        let tokenB = LibraryMutationPublication.observe(contextB) { _ in notifiedB += 1 }
        withExtendedLifetime([tokenA, tokenB]) {
            LibraryMutationPublication.publishPurge(purge, in: containerB)
            #expect(notifiedA == 0)
            #expect(notifiedB == 1)
            LibraryMutationPublication.publishPurge(purge, in: containerA)
            #expect(notifiedA == 1)
            #expect(purge.photoIDs == Set([photoA.id]))
        }
    }

    @Test func pendingUnsavedEditsAreDetectedPerSelection() throws {
        let container = try makeContainer()
        let caller = ModelContext(container)
        let target = try insertPhoto(in: container, name: "target.jpg")
        let other = try insertPhoto(in: container, name: "other.jpg")
        let targetID = target.id
        let fetched = try #require(try caller.fetch(FetchDescriptor<Photo>(predicate: #Predicate { $0.id == targetID })).first)
        #expect(LibraryMutationPublication.hasPendingChanges(affecting: [target.id], including: caller) == false)

        fetched.rating = 5
        #expect(LibraryMutationPublication.hasPendingChanges(affecting: [target.id], including: caller))
        #expect(LibraryMutationPublication.hasPendingChanges(affecting: [other.id], including: caller) == false)

        caller.rollback()
        let refetched = try #require(try caller.fetch(FetchDescriptor<Photo>(predicate: #Predicate { $0.id == targetID })).first)
        #expect(refetched.rating == 0)
        #expect(LibraryMutationPublication.hasPendingChanges(affecting: [target.id], including: caller) == false)
    }

    @Test func anOpenDraftProtectsItsSelectionWithoutDirtyModels() throws {
        let container = try makeContainer()
        let caller = ModelContext(container)
        let target = try insertPhoto(in: container)
        #expect(LibraryMutationPublication.hasPendingChanges(affecting: [target.id], including: caller) == false)
        let token = LibraryMutationPublication.beginDraft(affecting: [target.id], in: caller)
        #expect(LibraryMutationPublication.hasPendingChanges(affecting: [target.id], including: caller))
        #expect(LibraryMutationPublication.hasPendingChanges(affecting: [UUID()], including: caller) == false)
        token.end()
        #expect(LibraryMutationPublication.hasPendingChanges(affecting: [target.id], including: caller) == false)
    }
}

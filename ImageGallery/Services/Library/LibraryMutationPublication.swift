//
//  LibraryMutationPublication.swift
//  ImageGallery
//
//  Synchronously publishes committed library mutations to live window contexts.
//

import Foundation
import SwiftData
import os

/// Synchronous, container-scoped publication to live window contexts. Never
/// save or roll back a receiver; unrelated pending edits remain window-owned.
@MainActor
enum LibraryMutationPublication {
    struct Purge {
        let photoIDs: Set<UUID>
        let photoIDsByModelID: [PersistentIdentifier: UUID]
        let retiredModelIDs: Set<PersistentIdentifier>

        /// Capture while rows still exist, never fault a deleted Photo for ID.
        init(photos: [Photo], metadata: [PhotoMetadata] = [], memberships: [PhotoAlbumMembership] = []) {
            photoIDs = Set(photos.map(\.id))
            photoIDsByModelID = Dictionary(
                photos.map { ($0.persistentModelID, $0.id) }, uniquingKeysWith: { first, _ in first })
            retiredModelIDs = Set(photos.map(\.persistentModelID))
                .union(metadata.map(\.persistentModelID)).union(memberships.map(\.persistentModelID))
        }
    }
    nonisolated final class Token: Sendable {
        private let id: UUID
        fileprivate init(id: UUID) { self.id = id }
        deinit {
            let id = id
            Task { @MainActor in LibraryMutationPublication.observers[id] = nil }
        }
    }

    private final class Observer {
        weak var context: ModelContext?
        let didPublish: () -> Void
        let didPurge: (Purge) -> Void
        init(context: ModelContext, didPurge: @escaping (Purge) -> Void, didPublish: @escaping () -> Void) {
            self.context = context
            self.didPurge = didPurge
            self.didPublish = didPublish
        }
    }
    private static var observers: [UUID: Observer] = [:]

    private final class RetiredModels {
        weak var container: ModelContainer?
        var ids = Set<PersistentIdentifier>()
        init(container: ModelContainer) { self.container = container }
    }
    private static var retiredContainers: [ObjectIdentifier: RetiredModels] = [:]

    nonisolated final class DraftToken: Sendable {
        private let id: UUID
        fileprivate init(id: UUID) { self.id = id }
        @MainActor func end() { LibraryMutationPublication.drafts[id] = nil }
        deinit {
            let id = id
            Task { @MainActor in LibraryMutationPublication.drafts[id] = nil }
        }
    }

    private final class Draft {
        weak var context: ModelContext?
        let photoIDs: Set<UUID>
        init(context: ModelContext, photoIDs: Set<UUID>) {
            self.context = context
            self.photoIDs = photoIDs
        }
    }
    private static var drafts: [UUID: Draft] = [:]

    /// Protect UI-local drafts before debounce or Apply writes a model.
    /// Editors end their own token; one editor cannot release another's draft.
    static func beginDraft(affecting photoIDs: Set<UUID>, in context: ModelContext) -> DraftToken {
        drafts = drafts.filter { $0.value.context != nil }
        let id = UUID()
        drafts[id] = Draft(context: context, photoIDs: photoIDs)
        return DraftToken(id: id)
    }

    static func observe(
        _ context: ModelContext,
        didPurge: @escaping (Purge) -> Void = { _ in },
        didPublish: @escaping () -> Void = {}
    ) -> Token {
        observers = observers.filter { $0.value.context != nil }
        let id = UUID()
        observers[id] = Observer(context: context, didPurge: didPurge, didPublish: didPublish)
        return Token(id: id)
    }

    /// Notify histories synchronously after a successful database deletion.
    /// This deliberately does not fault deleted models into receiver contexts;
    /// UI/cache deletion reconciliation is a separate responsibility.
    static func publishPurge(_ purge: Purge, in container: ModelContainer) {
        retiredContainers = retiredContainers.filter { $0.value.container != nil }
        let key = ObjectIdentifier(container)
        if retiredContainers[key]?.container !== container {
            retiredContainers[key] = RetiredModels(container: container)
        }
        retiredContainers[key]?.ids.formUnion(purge.retiredModelIDs)
        let receivers = observers.values.filter { $0.context?.container === container }
        for receiver in receivers where receiver.context != nil { receiver.didPurge(purge) }
        observers = observers.filter { $0.value.context != nil }
    }

    /// Destructive deletion must not discard another window's pending edits.
    /// Include the caller even if it has not registered its UI subscription.
    /// Do not save/rollback editors or block unrelated photos/other libraries.
    static func hasPendingChanges(affecting photoIDs: Set<UUID>, including caller: ModelContext) -> Bool {
        if drafts.values.contains(where: {
            $0.context?.container === caller.container && !$0.photoIDs.isDisjoint(with: photoIDs)
        }) {
            return true
        }
        var contexts = [caller]
        contexts += observers.values.compactMap { observer in
            guard let context = observer.context, context.container === caller.container else { return nil }
            return context
        }
        var visited = Set<ObjectIdentifier>()
        retiredContainers = retiredContainers.filter { $0.value.container != nil }
        let retired = retiredContainers[ObjectIdentifier(caller.container)]?.ids ?? []
        func affectsSelection(_ model: any PersistentModel) -> Bool {
            // Known committed deletions may still be in a context's pending
            // mirror queue. Never fault their now-missing attributes for IDs.
            guard !retired.contains(model.persistentModelID) else { return false }
            if let photo = model as? Photo { return photoIDs.contains(photo.id) }
            if let record = model as? PhotoMetadata { return photoIDs.contains(record.photoID) }
            if let membership = model as? PhotoAlbumMembership { return photoIDs.contains(membership.photoID) }
            return false
        }
        var changed: [any PersistentModel] = []
        for context in contexts where visited.insert(ObjectIdentifier(context)).inserted {
            if (context.insertedModelsArray + context.deletedModelsArray).contains(where: affectsSelection) {
                return true
            }
            changed += context.changedModelsArray.filter(affectsSelection)
        }
        guard !changed.isEmpty else { return false }
        // A publication can mark model fields dirty even when every value
        // already equals the database. Compare against a fresh persisted
        // baseline, never save/rollback the editor merely to clear that flag.
        return differsFromPersisted(changed, photoIDs: photoIDs, container: caller.container)
    }

    private static func differsFromPersisted(
        _ changed: [any PersistentModel], photoIDs: Set<UUID>, container: ModelContainer
    ) -> Bool {
        do {
            let ids = Array(photoIDs)
            let persisted = ModelContext(container)
            let photos = try persisted.fetch(FetchDescriptor<Photo>(predicate: #Predicate { ids.contains($0.id) }))
            let photoStates = Dictionary(
                photos.map { ($0.id, PhotoState($0)) }, uniquingKeysWith: { first, _ in first })
            let metadata: [PhotoMetadata]
            if changed.contains(where: { $0 is PhotoMetadata }) {
                metadata = try persisted.fetch(
                    FetchDescriptor<PhotoMetadata>(predicate: #Predicate { ids.contains($0.photoID) }))
            } else {
                metadata = []
            }
            let metadataStates = Dictionary(
                metadata.map { ($0.photoID, MetadataState($0)) }, uniquingKeysWith: { first, _ in first })
            let memberships: [PhotoAlbumMembership]
            if changed.contains(where: { $0 is PhotoAlbumMembership }) {
                memberships = try persisted.fetch(
                    FetchDescriptor<PhotoAlbumMembership>(predicate: #Predicate { ids.contains($0.photoID) }))
            } else {
                memberships = []
            }
            let membershipStates = Dictionary(
                memberships.map { ($0.id, MembershipState($0)) }, uniquingKeysWith: { first, _ in first })
            for model in changed {
                if let photo = model as? Photo, PhotoState(photo) != photoStates[photo.id] { return true }
                if let record = model as? PhotoMetadata, MetadataState(record) != metadataStates[record.photoID] {
                    return true
                }
                if let membership = model as? PhotoAlbumMembership,
                    MembershipState(membership) != membershipStates[membership.id]
                {
                    return true
                }
            }
            return false
        } catch {
            Logger.swiftData.error(
                "Pending edit verification failed; refusing permanent deletion: \(error.localizedDescription, privacy: .private)"
            )
            return true
        }
    }

    @MainActor struct Transaction {
        private let photos: [UUID: PhotoState]
        private let metadata: [UUID: MetadataState]

        /// Capture the persisted baseline from a fresh isolated writer before
        /// mutation, not from a view context that already contains draft edits.
        init(photos: [Photo], metadata: [PhotoMetadata] = []) {
            self.photos = Dictionary(photos.map { ($0.id, PhotoState($0)) }, uniquingKeysWith: { first, _ in first })
            self.metadata = Dictionary(
                metadata.map { ($0.photoID, MetadataState($0)) }, uniquingKeysWith: { first, _ in first })
        }

        /// Call immediately after save, before awaiting or invoking UI code.
        func publish(photos: [Photo], metadata: [PhotoMetadata] = [], in container: ModelContainer) {
            let updated = photos.map(PhotoState.init)
            let updatedMetadata = metadata.map(MetadataState.init)
            let receivers = observers.values.filter { $0.context?.container === container }
            var visited: Set<ObjectIdentifier> = []
            for receiver in receivers {
                guard let context = receiver.context,
                    visited.insert(ObjectIdentifier(context)).inserted
                else { continue }
                for state in updated {
                    guard let photo = context.model(for: state.modelID) as? Photo, photo.id == state.id else {
                        continue
                    }
                    state.apply(from: self.photos[state.id], to: photo, in: context)
                }
                for state in updatedMetadata {
                    guard let record = context.model(for: state.modelID) as? PhotoMetadata,
                        record.photoID == state.photoID
                    else { continue }
                    state.apply(from: self.metadata[state.photoID], to: record)
                }
            }
            // Iterate a stable snapshot: callbacks may register another window.
            for receiver in receivers where receiver.context != nil { receiver.didPublish() }
            observers = observers.filter { $0.value.context != nil }
        }
    }
}

//
//  ContentSidebarEditor.swift
//  ImageGallery
//
//  Folder, smart-folder, and tag CRUD for the main-window sidebar. Each
//  operation saves through the shared context and reports failures through the
//  owning model. Reach it through `content.sidebarEditor`.
//

import os
import Foundation
import SwiftUI
import SwiftData

@MainActor
struct ContentSidebarEditor {
    let model: ContentViewModel

    // MARK: - Folders

    /// Only an explicit opt-in adds files. Keep browsing in place in that case.
    @discardableResult
    func createFolderFromAlert(including memberIDs: Set<UUID> = []) -> Bool {
        let trimmed = model.grid.newFolderName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let modelContext = model.modelContext else { return false }
        let members = memberIDs.isEmpty ? [] : model.grid.visiblePhotos.filter { memberIDs.contains($0.id) && !$0.isInTrash }
        guard members.count == memberIDs.count else { return false }
        let nextOrder = (model.grid.folders.map(\.order).max() ?? -1) + 1
        let folder = Folder(name: trimmed, order: nextOrder)
        folder.parentID = model.grid.newFolderParentID.flatMap { id in model.grid.folders.contains(where: { $0.id == id }) ? id : nil }
        if members.isEmpty {
            modelContext.insert(folder)
            guard modelContext.saveWithLog(onError: { [weak model] error in
                model?.present(GalleryError.folderOperationFailed(operation: .create, underlying: error))
            }) else {
                modelContext.delete(folder)
                return false
            }
            model.sidebarSelection = .folder(folder.id)
        } else {
            guard model.grid.createAlbum(folder, including: members) else { return false }
        }
        model.grid.newFolderParentID = nil
        Logger.app.info("createFolderFromAlert \(trimmed, privacy: .private) — order \(nextOrder)")
        return true
    }

    /// Creates a folder from an explicit name, bypassing alert UI state.
    @discardableResult
    func createFolderFromName(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let modelContext = model.modelContext else { return false }
        let nextOrder = (model.grid.folders.map(\.order).max() ?? -1) + 1
        let folder = Folder(name: trimmed, order: nextOrder)
        modelContext.insert(folder)
        let saved = modelContext.saveWithLog(onError: { [weak model] error in
            model?.present(GalleryError.folderOperationFailed(operation: .create, underlying: error))
        })
        guard saved else { return false }
        model.sidebarSelection = .folder(folder.id)
        Logger.app.info("createFolderFromName \(trimmed, privacy: .private) — success")
        return true
    }

    /// Creates and selects a smart folder.
    @discardableResult
    func createSmartFolder(name: String, iconName: String, filterState: FilterState) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let modelContext = model.modelContext else { return false }
        let nextOrder = (model.grid.sidebarEntityCache.smartFolders.map(\.order).max() ?? -1) + 1
        let sf = SmartFolder(
            name: trimmed,
            iconName: iconName,
            filterState: filterState,
            order: nextOrder
        )
        modelContext.insert(sf)
        let saved = modelContext.saveWithLog(onError: { [weak model] error in
            model?.present(GalleryError.smartFolderOperationFailed(operation: .create, underlying: error))
        })
        guard saved else { return false }
        model.sidebarSelection = .smartFolder(sf.id)
        return true
    }

    /// Recheck live entities before modifying saved criteria: the sidebar's
    /// view snapshot may lag behind an import, deletion, or undo.
    @discardableResult
    func removeUnavailableConditionsFromCurrentSmartFolder(
        save: (ModelContext) throws -> Void = { try $0.save() }
    ) -> Bool {
        guard let modelContext = model.modelContext, let project = model.grid.currentSmartFolder,
              project.modelContext === modelContext else { return false }
        do {
            let folders = try modelContext.fetch(FetchDescriptor<Folder>())
            let tags = try modelContext.fetch(FetchDescriptor<Tag>())
            var filter = project.decodedFilter
            let before = filter
            filter.folders.formIntersection(Set(folders.map(\.id)))
            filter.tags.formIntersection(Set(tags.map(\.id)))
            guard filter != before else { return false }
            let previousData = project.filterData
            project.updateFilter(filter)
            do {
                try save(modelContext)
                // A newly created smart project can retain the same criteria
                // as temporary filters. Remove only the matching orphaned IDs
                // after the saved project has been updated successfully.
                var temporaryFilter = model.filterState
                temporaryFilter.folders.subtract(before.folders.subtracting(filter.folders))
                temporaryFilter.tags.subtract(before.tags.subtracting(filter.tags))
                model.setFilterState(temporaryFilter)
                model.grid.invalidatePhotoData()
                return true
            } catch {
                // Restore only this field; rolling back the shared context
                // would discard unrelated pending user edits.
                project.filterData = previousData
                throw error
            }
        } catch {
            model.present(GalleryError.smartFolderOperationFailed(operation: .update, underlying: error))
            return false
        }
    }

    /// Smart folders only own their saved filter, so deleting one never
    /// touches the photos that happened to match it.
    func deleteSmartFolder(_ smartFolder: SmartFolder) {
        guard let modelContext = model.modelContext else { return }
        let deletedID = smartFolder.id
        modelContext.delete(smartFolder)
        let saved = modelContext.saveWithLog(onError: { [weak model] error in
            model?.present(GalleryError.smartFolderOperationFailed(operation: .delete, underlying: error))
        })
        guard saved else { return }

        model.grid.sidebarEntityCache.smartFolders.removeAll { $0.id == deletedID }
        if model.sidebarSelection == .smartFolder(deletedID) {
            model.sidebarSelection = .all
        }
        Logger.app.info("deleteSmartFolder \(deletedID.uuidString, privacy: .public)")
    }

    /// Opens the native rename alert seeded with the current smart-folder name.
    func prepareRenameSmartFolder(_ smartFolder: SmartFolder) {
        model.grid.renameSmartFolderID = smartFolder.id
        model.grid.renameSmartFolderName = smartFolder.name
        model.grid.showingRenameSmartFolderAlert = true
    }

    func confirmRenameSmartFolder() {
        let trimmed = model.grid.renameSmartFolderName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let id = model.grid.renameSmartFolderID else { return }
        guard let smartFolder = model.grid.sidebarEntityCache.smartFolders.first(where: { $0.id == id }) else { return }
        guard smartFolder.name != trimmed else { return }

        smartFolder.name = trimmed
        let saved = model.modelContext?.saveWithLog(onError: { [weak model] error in
            model?.present(GalleryError.smartFolderOperationFailed(operation: .rename, underlying: error))
        }) ?? false
        guard saved else { return }

        model.grid.renameSmartFolderID = nil
        model.grid.renameSmartFolderName = ""
        Logger.app.info("renameSmartFolder \(id.uuidString, privacy: .public) — \(trimmed, privacy: .private)")
    }

    func deleteFolder(_ folder: Folder) {
        guard let modelContext = model.modelContext else { return }
        let deletedID = folder.id
        let memberships: [PhotoAlbumMembership]
        do {
            memberships = try modelContext.fetch(FetchDescriptor<PhotoAlbumMembership>(
                predicate: #Predicate { $0.albumID == deletedID }
            ))
        } catch {
            // A failed membership read must not be treated as an empty album.
            // Continuing would delete the folder while retaining links that
            // still reference it, leaving the sidebar and filters incoherent.
            model.present(GalleryError.folderOperationFailed(operation: .delete, underlying: error))
            return
        }
        for membership in memberships {
            modelContext.delete(membership)
        }
        // Removing a project preserves its children and their media.
        for child in model.grid.folders where child.parentID == deletedID {
            child.parentID = folder.parentID
        }
        modelContext.delete(folder)
        let saved = modelContext.saveWithLog(onError: { [weak model] error in
            model?.present(GalleryError.folderOperationFailed(operation: .delete, underlying: error))
        })
        guard saved else { return }

        model.grid.folders.removeAll { $0.id == deletedID }
        model.grid.replaceAlbumMemberships(
            model.grid.albumIndex.memberships.filter { $0.albumID != deletedID }
        )
        if model.sidebarSelection == .folder(deletedID) {
            model.sidebarSelection = .all
        }
        Logger.app.info("deleteFolder \(deletedID.uuidString, privacy: .public)")
    }

    /// Reparenting moves the project itself; memberships and files remain untouched.
    func moveFolder(_ folder: Folder, to parentID: UUID?) {
        guard let modelContext = model.modelContext, parentID != folder.id else { return }
        var ancestor = parentID
        var visited: Set<UUID> = []
        while let id = ancestor {
            guard visited.insert(id).inserted, id != folder.id,
                  let parent = model.grid.folders.first(where: { $0.id == id }) else { return }
            ancestor = parent.parentID
        }
        guard folder.parentID != parentID else { return }
        folder.parentID = parentID
        guard modelContext.saveWithLog(onError: { [weak model] error in
            model?.present(GalleryError.folderOperationFailed(operation: .rename, underlying: error))
        }) else { modelContext.rollback(); return }
        model.grid.replaceFolders(model.grid.folders)
    }

    func prepareRenameFolder(_ folder: Folder) {
        model.grid.renameFolderID = folder.id
        model.grid.renameFolderName = folder.name
        model.grid.showingRenameFolderAlert = true
    }

    func confirmRenameFolder() {
        let trimmed = model.grid.renameFolderName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let id = model.grid.renameFolderID else { return }
        guard let folder = model.grid.folders.first(where: { $0.id == id }) else { return }
        guard folder.name != trimmed else { return }

        folder.name = trimmed
        let saved = model.modelContext?.saveWithLog(onError: { [weak model] error in
            model?.present(GalleryError.folderOperationFailed(operation: .rename, underlying: error))
        }) ?? false
        guard saved else { return }
        model.grid.replaceFolders(model.grid.folders)

        model.grid.renameFolderID = nil
        model.grid.renameFolderName = ""
        Logger.app.info("renameFolder \(id.uuidString, privacy: .public) — \(trimmed, privacy: .private)")
    }

    // MARK: - Tags

    func createTagFromAlert() {
        _ = createTagFromName(model.grid.newTagName)
    }

    @discardableResult
    func createTagFromName(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let modelContext = model.modelContext else { return false }

        if let existing = model.grid.allTags.first(where: { $0.name.lowercased() == trimmed.lowercased() }) {
            model.sidebarSelection = .tag(existing.id)
            Logger.app.info("createTagFromName \(trimmed, privacy: .private) — selected existing tag")
            return true
        }

        let nextOrder = (model.grid.allTags.map(\.order).max() ?? -1) + 1
        let tag = Tag(name: trimmed, order: nextOrder)
        modelContext.insert(tag)

        let saved = modelContext.saveWithLog(onError: { [weak model] error in
            model?.present(GalleryError.tagOperationFailed(operation: .create, underlying: error))
        })
        guard saved else { return false }

        model.grid.allTags.append(tag)
        model.sidebarSelection = .tag(tag.id)
        Logger.app.info("createTagFromName \(trimmed, privacy: .private) — order \(nextOrder)")
        return true
    }

    func deleteTag(_ tag: Tag) {
        guard let modelContext = model.modelContext else { return }
        let deletedID = tag.id
        modelContext.delete(tag)
        let saved = modelContext.saveWithLog(onError: { [weak model] error in
            model?.present(GalleryError.tagOperationFailed(operation: .delete, underlying: error))
        })
        guard saved else { return }

        model.grid.allTags.removeAll { $0.id == deletedID }
        if model.sidebarSelection == .tag(deletedID) {
            model.sidebarSelection = .all
        }
        Logger.app.info("deleteTag \(deletedID.uuidString, privacy: .public)")
    }

    func prepareRenameTag(_ tag: Tag) {
        model.grid.renameTagID = tag.id
        model.grid.renameTagName = tag.name
        model.grid.showingRenameTagAlert = true
    }

    func mergeTag(_ source: Tag, into destination: Tag) {
        guard source.id != destination.id, let modelContext = model.modelContext else { return }
        let sourceID = source.id
        let destinationID = destination.id

        for photo in model.grid.allPhotos where photo.tags.contains(where: { $0.id == sourceID }) {
            if !photo.tags.contains(where: { $0.id == destinationID }) {
                photo.tags.append(destination)
            }
            photo.tags.removeAll { $0.id == sourceID }
        }
        modelContext.delete(source)
        let saved = modelContext.saveWithLog(onError: { [weak model] error in
            model?.present(GalleryError.tagOperationFailed(operation: .merge, underlying: error))
        })
        guard saved else { return }

        model.grid.allTags.removeAll { $0.id == sourceID }
        if model.sidebarSelection == .tag(sourceID) {
            model.sidebarSelection = .tag(destinationID)
        }
        model.grid.invalidatePhotoData()
        Logger.app.info("mergeTag \(sourceID.uuidString, privacy: .public) into \(destinationID.uuidString, privacy: .public)")
    }

    func confirmRenameTag() {
        let trimmed = model.grid.renameTagName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let id = model.grid.renameTagID else { return }
        guard let tag = model.grid.allTags.first(where: { $0.id == id }) else { return }
        guard tag.name != trimmed else { return }
        guard !model.grid.allTags.contains(where: { $0.id != id && $0.name.lowercased() == trimmed.lowercased() }) else { return }

        tag.name = trimmed
        let saved = model.modelContext?.saveWithLog(onError: { [weak model] error in
            model?.present(GalleryError.tagOperationFailed(operation: .rename, underlying: error))
        }) ?? false
        guard saved else { return }
        model.grid.invalidatePhotoData()

        model.grid.renameTagID = nil
        model.grid.renameTagName = ""
        Logger.app.info("renameTag \(id.uuidString, privacy: .public) — \(trimmed, privacy: .private)")
    }
}

extension ContentViewModel {
    /// Folder, smart-folder, and tag editing bound to this model.
    var sidebarEditor: ContentSidebarEditor { ContentSidebarEditor(model: self) }
}

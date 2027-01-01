//
//  ContentViewModel+Folder.swift
//  ImageGallery
//
//  Folder and smart-folder CRUD operations.
//

import os
import Foundation
import SwiftUI
import SwiftData

extension ContentViewModel {

    /// Only an explicit opt-in adds files. Keep browsing in place in that case.
    @discardableResult
    func createFolderFromAlert(including memberIDs: Set<UUID> = []) -> Bool {
        let trimmed = grid.newFolderName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let modelContext else { return false }
        let members = memberIDs.isEmpty ? [] : grid.visiblePhotos.filter { memberIDs.contains($0.id) && !$0.isInTrash }
        guard members.count == memberIDs.count else { return false }
        let nextOrder = (grid.folders.map(\.order).max() ?? -1) + 1
        let folder = Folder(name: trimmed, order: nextOrder)
        folder.parentID = grid.newFolderParentID.flatMap { id in grid.folders.contains(where: { $0.id == id }) ? id : nil }
        if members.isEmpty {
            modelContext.insert(folder)
            guard modelContext.saveWithLog(onError: { [weak self] error in
                self?.present(GalleryError.folderOperationFailed(operation: .create, underlying: error))
            }) else {
                modelContext.delete(folder)
                return false
            }
            sidebarSelection = .folder(folder.id)
        } else {
            guard grid.createAlbum(folder, including: members) else { return false }
        }
        grid.newFolderParentID = nil
        Logger.app.info("createFolderFromAlert \(trimmed, privacy: .private) — order \(nextOrder)")
        return true
    }

    /// Creates a folder from an explicit name, bypassing alert UI state.
    @discardableResult
    func createFolderFromName(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let modelContext else { return false }
        let nextOrder = (grid.folders.map(\.order).max() ?? -1) + 1
        let folder = Folder(name: trimmed, order: nextOrder)
        modelContext.insert(folder)
        let saved = modelContext.saveWithLog(onError: { [weak self] error in
            self?.present(GalleryError.folderOperationFailed(operation: .create, underlying: error))
        })
        guard saved else { return false }
        sidebarSelection = .folder(folder.id)
        Logger.app.info("createFolderFromName \(trimmed, privacy: .private) — success")
        return true
    }

    /// Creates and selects a smart folder.
    @discardableResult
    func createSmartFolder(name: String, iconName: String, filterState: FilterState) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let modelContext else { return false }
        let nextOrder = (grid.sidebarEntityCache.smartFolders.map(\.order).max() ?? -1) + 1
        let sf = SmartFolder(
            name: trimmed,
            iconName: iconName,
            filterState: filterState,
            order: nextOrder
        )
        modelContext.insert(sf)
        let saved = modelContext.saveWithLog(onError: { [weak self] error in
            self?.present(GalleryError.smartFolderOperationFailed(operation: .create, underlying: error))
        })
        guard saved else { return false }
        sidebarSelection = .smartFolder(sf.id)
        return true
    }

    /// Recheck live entities before modifying saved criteria: the sidebar's
    /// view snapshot may lag behind an import, deletion, or undo.
    @discardableResult
    func removeUnavailableConditionsFromCurrentSmartFolder(
        save: (ModelContext) throws -> Void = { try $0.save() }
    ) -> Bool {
        guard let modelContext, let project = grid.currentSmartFolder,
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
                var temporaryFilter = filterState
                temporaryFilter.folders.subtract(before.folders.subtracting(filter.folders))
                temporaryFilter.tags.subtract(before.tags.subtracting(filter.tags))
                setFilterState(temporaryFilter)
                grid.invalidatePhotoData()
                return true
            } catch {
                // Restore only this field; rolling back the shared context
                // would discard unrelated pending user edits.
                project.filterData = previousData
                throw error
            }
        } catch {
            present(GalleryError.smartFolderOperationFailed(operation: .update, underlying: error))
            return false
        }
    }

    /// Smart folders only own their saved filter, so deleting one never
    /// touches the photos that happened to match it.
    func deleteSmartFolder(_ smartFolder: SmartFolder) {
        guard let modelContext else { return }
        let deletedID = smartFolder.id
        modelContext.delete(smartFolder)
        let saved = modelContext.saveWithLog(onError: { [weak self] error in
            self?.present(GalleryError.smartFolderOperationFailed(operation: .delete, underlying: error))
        })
        guard saved else { return }

        grid.sidebarEntityCache.smartFolders.removeAll { $0.id == deletedID }
        if sidebarSelection == .smartFolder(deletedID) {
            sidebarSelection = .all
        }
        Logger.app.info("deleteSmartFolder \(deletedID.uuidString, privacy: .public)")
    }

    /// Opens the native rename alert seeded with the current smart-folder name.
    func prepareRenameSmartFolder(_ smartFolder: SmartFolder) {
        grid.renameSmartFolderID = smartFolder.id
        grid.renameSmartFolderName = smartFolder.name
        grid.showingRenameSmartFolderAlert = true
    }

    func confirmRenameSmartFolder() {
        let trimmed = grid.renameSmartFolderName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let id = grid.renameSmartFolderID else { return }
        guard let smartFolder = grid.sidebarEntityCache.smartFolders.first(where: { $0.id == id }) else { return }
        guard smartFolder.name != trimmed else { return }

        smartFolder.name = trimmed
        let saved = modelContext?.saveWithLog(onError: { [weak self] error in
            self?.present(GalleryError.smartFolderOperationFailed(operation: .rename, underlying: error))
        }) ?? false
        guard saved else { return }

        grid.renameSmartFolderID = nil
        grid.renameSmartFolderName = ""
        Logger.app.info("renameSmartFolder \(id.uuidString, privacy: .public) — \(trimmed, privacy: .private)")
    }

    func deleteFolder(_ folder: Folder) {
        guard let modelContext else { return }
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
            present(GalleryError.folderOperationFailed(operation: .delete, underlying: error))
            return
        }
        for membership in memberships {
            modelContext.delete(membership)
        }
        // Removing a project preserves its children and their media.
        for child in grid.folders where child.parentID == deletedID {
            child.parentID = folder.parentID
        }
        modelContext.delete(folder)
        let saved = modelContext.saveWithLog(onError: { [weak self] error in
            self?.present(GalleryError.folderOperationFailed(operation: .delete, underlying: error))
        })
        guard saved else { return }

        grid.folders.removeAll { $0.id == deletedID }
        grid.replaceAlbumMemberships(
            grid.albumIndex.memberships.filter { $0.albumID != deletedID }
        )
        if sidebarSelection == .folder(deletedID) {
            sidebarSelection = .all
        }
        Logger.app.info("deleteFolder \(deletedID.uuidString, privacy: .public)")
    }

    /// Reparenting moves the project itself; memberships and files remain untouched.
    func moveFolder(_ folder: Folder, to parentID: UUID?) {
        guard let modelContext, parentID != folder.id else { return }
        var ancestor = parentID
        var visited: Set<UUID> = []
        while let id = ancestor {
            guard visited.insert(id).inserted, id != folder.id,
                  let parent = grid.folders.first(where: { $0.id == id }) else { return }
            ancestor = parent.parentID
        }
        guard folder.parentID != parentID else { return }
        folder.parentID = parentID
        guard modelContext.saveWithLog(onError: { [weak self] error in
            self?.present(GalleryError.folderOperationFailed(operation: .rename, underlying: error))
        }) else { modelContext.rollback(); return }
        grid.replaceFolders(grid.folders)
    }

    func prepareRenameFolder(_ folder: Folder) {
        grid.renameFolderID = folder.id
        grid.renameFolderName = folder.name
        grid.showingRenameFolderAlert = true
    }

    func confirmRenameFolder() {
        let trimmed = grid.renameFolderName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let id = grid.renameFolderID else { return }
        guard let folder = grid.folders.first(where: { $0.id == id }) else { return }
        guard folder.name != trimmed else { return }

        folder.name = trimmed
        let saved = modelContext?.saveWithLog(onError: { [weak self] error in
            self?.present(GalleryError.folderOperationFailed(operation: .rename, underlying: error))
        }) ?? false
        guard saved else { return }
        grid.replaceFolders(grid.folders)

        grid.renameFolderID = nil
        grid.renameFolderName = ""
        Logger.app.info("renameFolder \(id.uuidString, privacy: .public) — \(trimmed, privacy: .private)")
    }
}

//
//  ContentViewModel+Tag.swift
//  ImageGallery
//
//  Tag creation entry points used by the Photos-style sidebar.
//

import Foundation
import os
import SwiftData

extension ContentViewModel {
    func createTagFromAlert() {
        _ = createTagFromName(grid.newTagName)
    }

    @discardableResult
    func createTagFromName(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let modelContext else { return false }

        if let existing = grid.allTags.first(where: { $0.name.lowercased() == trimmed.lowercased() }) {
            sidebarSelection = .tag(existing.id)
            Logger.app.info("createTagFromName \(trimmed, privacy: .private) — selected existing tag")
            return true
        }

        let nextOrder = (grid.allTags.map(\.order).max() ?? -1) + 1
        let tag = Tag(name: trimmed, order: nextOrder)
        modelContext.insert(tag)

        let saved = modelContext.saveWithLog(onError: { [weak self] error in
            self?.present(GalleryError.tagOperationFailed(operation: .create, underlying: error))
        })
        guard saved else { return false }

        grid.allTags.append(tag)
        sidebarSelection = .tag(tag.id)
        Logger.app.info("createTagFromName \(trimmed, privacy: .private) — order \(nextOrder)")
        return true
    }

    func deleteTag(_ tag: Tag) {
        guard let modelContext else { return }
        let deletedID = tag.id
        modelContext.delete(tag)
        let saved = modelContext.saveWithLog(onError: { [weak self] error in
            self?.present(GalleryError.tagOperationFailed(operation: .delete, underlying: error))
        })
        guard saved else { return }

        grid.allTags.removeAll { $0.id == deletedID }
        if sidebarSelection == .tag(deletedID) {
            sidebarSelection = .all
        }
        Logger.app.info("deleteTag \(deletedID.uuidString, privacy: .public)")
    }

    func prepareRenameTag(_ tag: Tag) {
        grid.renameTagID = tag.id
        grid.renameTagName = tag.name
        grid.showingRenameTagAlert = true
    }

    func confirmRenameTag() {
        let trimmed = grid.renameTagName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let id = grid.renameTagID else { return }
        guard let tag = grid.allTags.first(where: { $0.id == id }) else { return }
        guard tag.name != trimmed else { return }
        guard !grid.allTags.contains(where: { $0.id != id && $0.name.lowercased() == trimmed.lowercased() }) else { return }

        tag.name = trimmed
        let saved = modelContext?.saveWithLog(onError: { [weak self] error in
            self?.present(GalleryError.tagOperationFailed(operation: .rename, underlying: error))
        }) ?? false
        guard saved else { return }
        grid.invalidatePhotoData()

        grid.renameTagID = nil
        grid.renameTagName = ""
        Logger.app.info("renameTag \(id.uuidString, privacy: .public) — \(trimmed, privacy: .private)")
    }
}

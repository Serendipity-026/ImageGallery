//
//  AlbumOverviewSheets.swift
//  ImageGallery
//
//  Album overview modal sheets: manual ordering and folder management.
//

import Foundation
import SwiftUI

struct AlbumManualOrderSheet: View {
    let albums: [Folder]
    let onSave: ([Folder]) -> String?
    @Environment(\.dismiss) private var dismiss
    @State private var orderedAlbums: [Folder]
    @State private var saveFailureMessage: String?

    init(albums: [Folder], onSave: @escaping ([Folder]) -> String?) {
        self.albums = albums
        self.onSave = onSave
        _orderedAlbums = State(initialValue: albums)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            Text(Copy.albumAdjustOrder)
                .font(Typography.title3.weight(.semibold))
            Text(Copy.albumAdjustOrderHint)
                .font(Typography.subheadline)
                .foregroundStyle(Surface.textSecondary)
            List {
                ForEach(orderedAlbums) { album in
                    Label(album.name, systemImage: album.icon)
                }
                .onMove { source, destination in
                    orderedAlbums.move(fromOffsets: source, toOffset: destination)
                }
            }
            .frame(minWidth: 330, minHeight: 280)

            HStack {
                Spacer()
                Button(Copy.cancel) { dismiss() }
                .sheetSecondaryActionStyle()
                .keyboardShortcut(.cancelAction)
                Button(Copy.albumSheetSave) {
                    if let failure = onSave(orderedAlbums) {
                        saveFailureMessage = failure
                    } else {
                        dismiss()
                    }
                }
                .sheetPrimaryActionStyle()
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(Spacing.xl)
        .alert(
            Copy.albumAdjustOrder,
            isPresented: Binding(
                get: { saveFailureMessage != nil },
                set: { if !$0 { saveFailureMessage = nil } }
            )
        ) {
            Button(Copy.ok) { saveFailureMessage = nil }
        } message: {
            Text(saveFailureMessage ?? "")
        }
    }
}

struct AlbumFolderManagerSheet: View {
    let albums: [Folder]
    let onSave: (AlbumFolderState) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var state: AlbumFolderState
    @State private var newFolderName = ""

    init(
        initialState: AlbumFolderState,
        albums: [Folder],
        onSave: @escaping (AlbumFolderState) -> Void
    ) {
        self.albums = albums
        self.onSave = onSave
        _state = State(initialValue: initialState)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            Text(Copy.albumFolderManagerTitle)
                .font(Typography.title3.weight(.semibold))
            Text(Copy.albumFolderManageHint)
                .font(Typography.subheadline)
                .foregroundStyle(Surface.textSecondary)

            HStack(spacing: Spacing.sm) {
                TextField(Copy.albumFolderName, text: $newFolderName)
                    .onSubmit(addRootFolder)
                Button(Copy.albumFolderAdd, action: addRootFolder)
                    .disabled(newFolderName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            if state.folders.isEmpty {
                ContentUnavailableView(
                    Copy.albumFolderEmptyTitle,
                    systemImage: "folder",
                    description: Text(Copy.albumFolderEmptyMessage)
                )
                .frame(minHeight: 210)
            } else {
                List {
                    ForEach($state.folders) { $folder in
                        VStack(alignment: .leading, spacing: Spacing.sm) {
                            HStack(spacing: Spacing.sm) {
                                Image(systemName: "folder.fill")
                                    .foregroundStyle(Surface.textSecondary)
                                TextField(Copy.albumFolderName, text: $folder.name)
                                Spacer()
                                Button(role: .destructive) {
                                    state.removeFolder(id: folder.id)
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.borderless)
                                .help(Copy.albumFolderDeleteHint)
                                .accessibilityLabel(Copy.a11yDeleteAlbumFolder)
                            }

                            Picker(Copy.albumFolderParent, selection: $folder.parentID) {
                                Text(Copy.albumFolderTopLevel)
                                    .tag(nil as UUID?)
                                ForEach(availableParents(for: folder)) { candidate in
                                    Text(state.displayPath(for: candidate)).tag(candidate.id as UUID?)
                                }
                            }
                            .pickerStyle(.menu)
                            .controlSize(.small)
                        }
                        .padding(.vertical, Spacing.xxs)
                    }
                }
                .frame(minWidth: 460, minHeight: 280)
            }

            HStack {
                Spacer()
                Button(Copy.cancel) { dismiss() }
                    .sheetSecondaryActionStyle()
                    .keyboardShortcut(.cancelAction)
                Button(Copy.albumSheetSave) {
                    state.normalize(for: albums)
                    onSave(state)
                    dismiss()
                }
                .sheetPrimaryActionStyle()
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(Spacing.xl)
    }

    private func addRootFolder() {
        state.addFolder(named: newFolderName)
        newFolderName = ""
    }

    private func availableParents(for folder: AlbumFolder) -> [AlbumFolder] {
        state.folders.filter { candidate in
            candidate.id != folder.id && !isDescendant(candidate.id, of: folder.id)
        }
    }

    private func isDescendant(_ candidateID: UUID, of ancestorID: UUID) -> Bool {
        var parentID = state.folders.first(where: { $0.id == candidateID })?.parentID
        var visited = Set<UUID>()
        while let id = parentID, visited.insert(id).inserted {
            if id == ancestorID { return true }
            parentID = state.folders.first(where: { $0.id == id })?.parentID
        }
        return false
    }
}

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
        AppDialog(title: Copy.Library.albumAdjustOrder, message: Copy.Library.albumAdjustOrderHint) {
            List {
                ForEach(orderedAlbums) { album in
                    Label(album.name, systemImage: album.icon)
                }
                .onMove { source, destination in
                    orderedAlbums.move(fromOffsets: source, toOffset: destination)
                }
            }
            .frame(minWidth: 330, minHeight: 140, idealHeight: 280, maxHeight: 280)

        } actions: {
            Button(Copy.Navigation.cancel, role: .cancel) { dismiss() }
                .sheetSecondaryActionStyle()
                .keyboardShortcut(.cancelAction)
            Button(Copy.Library.albumSheetSave) {
                if let failure = onSave(orderedAlbums) {
                    saveFailureMessage = failure
                } else {
                    dismiss()
                }
            }
            .sheetPrimaryActionStyle()
            .keyboardShortcut(.defaultAction)
        }
        .sheet(isPresented: Binding(
                get: { saveFailureMessage != nil },
                set: { if !$0 { saveFailureMessage = nil } }
            )) {
            AppInformationDialog(title: Copy.Library.albumAdjustOrder, message: saveFailureMessage ?? "")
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
        AppDialog(title: Copy.Library.albumFolderManagerTitle, message: Copy.Library.albumFolderManageHint, width: 510) {
            HStack(spacing: Spacing.sm) {
                TextField(formPrompt: Copy.Library.albumFolderName, text: $newFolderName)
                    .formField()
                    .onSubmit(addRootFolder)
                Button(Copy.Library.albumFolderAdd, action: addRootFolder)
                    .sheetSecondaryActionStyle()
                    .disabled(newFolderName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            if state.folders.isEmpty {
                ContentUnavailableView(
                    Copy.Library.albumFolderEmptyTitle,
                    systemImage: "folder",
                    description: Text(Copy.Library.albumFolderEmptyMessage)
                )
                .frame(minHeight: 210)
            } else {
                List {
                    ForEach($state.folders) { $folder in
                        VStack(alignment: .leading, spacing: Spacing.sm) {
                            HStack(spacing: Spacing.sm) {
                                Image(systemName: "folder.fill")
                                    .foregroundStyle(Surface.textSecondary)
                                TextField(formPrompt: Copy.Library.albumFolderName, text: $folder.name)
                                    .formField()
                                Spacer()
                                Button(role: .destructive) {
                                    state.removeFolder(id: folder.id)
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.borderless)
                                .help(Copy.Library.albumFolderDeleteHint)
                                .accessibilityLabel(Copy.Accessibility.a11yDeleteAlbumFolder)
                            }

                            Picker(Copy.Library.albumFolderParent, selection: $folder.parentID) {
                                Text(Copy.Library.albumFolderTopLevel)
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
                .frame(minWidth: 460, minHeight: 140, idealHeight: 280, maxHeight: 280)
            }

        } actions: {
            Button(Copy.Navigation.cancel, role: .cancel) { dismiss() }
                .sheetSecondaryActionStyle()
                .keyboardShortcut(.cancelAction)
            Button(Copy.Library.albumSheetSave) {
                state.normalize(for: albums)
                onSave(state)
                dismiss()
            }
            .sheetPrimaryActionStyle()
            .keyboardShortcut(.defaultAction)
        }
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

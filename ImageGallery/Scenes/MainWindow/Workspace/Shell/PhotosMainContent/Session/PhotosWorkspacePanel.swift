//
//  PhotosWorkspacePanel.swift
//  ImageGallery
//
//  Centered creation and search panel mounted by `PhotosMainContentView`.
//

import SwiftUI

struct PhotosWorkspacePanel: View {
    @Bindable var model: ContentViewModel
    @Binding var newProjectMembers: Set<UUID>
    @Binding var isSearchFocused: Bool
    let isViewerPresented: Bool
    let showingSearch: Bool
    let onDismiss: () -> Void
    @FocusState.Binding var isCreationFocused: Bool

    var body: some View {
        if model.grid.showingNewFolderAlert || model.grid.showingNewTagAlert || showingSearch {
            ZStack {
                Color.black.opacity(0.12)
                    .contentShape(Rectangle())
                    .onTapGesture { onDismiss() }
                VStack(alignment: .leading, spacing: Spacing.md) {
                    if model.grid.showingNewFolderAlert {
                        Text(Copy.Navigation.newAlbum).font(Typography.panelHeading)
                        TextField(formPrompt: Copy.Navigation.folderNamePlaceholder, text: Binding(
                            get: { model.grid.newFolderName }, set: { model.grid.newFolderName = $0 }
                        ))
                        .formField(focus: $isCreationFocused)
                        .onSubmit { confirmWorkspaceCreation() }
                        let candidates = projectCandidates
                        if !candidates.isEmpty {
                            Toggle(isOn: Binding(
                                get: { !newProjectMembers.isEmpty && newProjectMembers == candidates },
                                set: { newProjectMembers = $0 ? candidates : [] }
                            )) {
                                Text(Copy.Navigation.addToAlbum + " · " + Copy.Panel.selectedCount(candidates.count))
                            }
                            .toggleStyle(.checkbox)
                            .accessibilityIdentifier("includeSelectionInProject")
                        }
                        creationButtons
                    } else if model.grid.showingNewTagAlert {
                        Text(Copy.Navigation.newTag).font(Typography.panelHeading)
                        TextField(formPrompt: Copy.Navigation.tagNamePlaceholder, text: Binding(
                            get: { model.grid.newTagName }, set: { model.grid.newTagName = $0 }
                        ))
                        .formField(focus: $isCreationFocused)
                        .onSubmit { confirmWorkspaceCreation() }
                        creationButtons
                    } else {
                        PhotosSearchPanel(model: model, isSearchFocused: $isSearchFocused, onDismiss: onDismiss)
                    }
                }
                .padding(Spacing.xl)
                .frame(width: showingSearch ? 460 : 360, alignment: .leading)
                .modifier(FeedbackSurface(tone: .neutral, isPanel: true))
                .task {
                    await Task.yield()
                    if model.grid.showingNewFolderAlert || model.grid.showingNewTagAlert {
                        isCreationFocused = true
                    } else {
                        isSearchFocused = true
                    }
                }
                .onCommand(Selector(("undo:"))) {
                    (NSApp.keyWindow?.firstResponder as? NSTextView)?.undoManager?.undo()
                }
                .onCommand(Selector(("redo:"))) {
                    (NSApp.keyWindow?.firstResponder as? NSTextView)?.undoManager?.redo()
                }
                .onExitCommand { onDismiss() }
            }
        }
    }

    private var projectCandidates: Set<UUID> {
        guard model.sidebarSelection != .recentlyDeleted,
              !WorkspaceSubtitlePolicy.isCollectionOverview(model.sidebarSelection) else { return [] }
        if isViewerPresented, let id = model.grid.immersivePhotoID { return [id] }
        return model.grid.selection.selectedIDs
    }

    private var canCreate: Bool {
        let name = model.grid.showingNewFolderAlert ? model.grid.newFolderName : model.grid.newTagName
        return !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var creationButtons: some View {
        AppDialogActions {
            Button(Copy.Navigation.cancel) { onDismiss() }
                .sheetSecondaryActionStyle()
                .keyboardShortcut(.cancelAction)
            Button(Copy.Navigation.create) { confirmWorkspaceCreation() }
                .disabled(!canCreate)
                .sheetPrimaryActionStyle()
                .keyboardShortcut(.defaultAction)
        }
    }

    private func confirmWorkspaceCreation() {
        guard canCreate else { return }
        if model.grid.showingNewFolderAlert {
            guard newProjectMembers.isEmpty || newProjectMembers == projectCandidates else {
                newProjectMembers = []
                return
            }
            guard model.sidebarEditor.createFolderFromAlert(including: newProjectMembers) else { return }
            model.grid.showingNewFolderAlert = false
            model.grid.newFolderName = ""
        } else if model.grid.showingNewTagAlert {
            guard model.sidebarEditor.createTagFromName(model.grid.newTagName) else { return }
            model.grid.showingNewTagAlert = false
            model.grid.newTagName = ""
        }
    }
}

import SwiftUI

extension PhotosMainContentView {
    @ViewBuilder
    var centeredWorkspacePanel: some View {
        if model.grid.showingNewFolderAlert || model.grid.showingNewTagAlert || showingSearch {
            ZStack {
                Color.black.opacity(0.12)
                    .contentShape(Rectangle())
                    .onTapGesture { dismissWorkspacePanel() }
                VStack(alignment: .leading, spacing: Spacing.md) {
                    if model.grid.showingNewFolderAlert {
                        Text(Copy.newFolder).font(Typography.panelHeading)
                        Text(Copy.newFolderPrompt).font(Typography.caption).foregroundStyle(Surface.textSecondary)
                        TextField(formPrompt: Copy.folderNamePlaceholder, text: Binding(
                            get: { model.grid.newFolderName }, set: { model.grid.newFolderName = $0 }
                        ))
                        .formField(focus: $isCreationFocused)
                        .onSubmit { confirmWorkspaceCreation() }
                        creationButtons
                    } else if model.grid.showingNewTagAlert {
                        Text(Copy.newTag).font(Typography.panelHeading)
                        TextField(formPrompt: Copy.tagNamePlaceholder, text: Binding(
                            get: { model.grid.newTagName }, set: { model.grid.newTagName = $0 }
                        ))
                        .formField(focus: $isCreationFocused)
                        .onSubmit { confirmWorkspaceCreation() }
                        creationButtons
                    } else {
                        searchPanelContent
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
                .onExitCommand { dismissWorkspacePanel() }
            }
        }
    }

    private var creationButtons: some View {
        AppDialogActions {
            Button(Copy.cancel) { dismissWorkspacePanel() }
                .sheetSecondaryActionStyle()
                .keyboardShortcut(.cancelAction)
            Button(Copy.create) { confirmWorkspaceCreation() }
                .sheetPrimaryActionStyle()
                .keyboardShortcut(.defaultAction)
        }
    }

    func dismissWorkspacePanel() {
        model.grid.showingNewFolderAlert = false
        model.grid.showingNewTagAlert = false
        model.grid.newFolderName = ""
        model.grid.newTagName = ""
        isSearchFocused = false
        selectedSuggestionID = nil
        showingSearch = false
    }

    private func confirmWorkspaceCreation() {
        if model.grid.showingNewFolderAlert {
            model.grid.showingNewFolderAlert = false
            model.createFolderFromAlert()
            model.grid.newFolderName = ""
        } else if model.grid.showingNewTagAlert {
            model.grid.showingNewTagAlert = false
            model.createTagFromAlert()
            model.grid.newTagName = ""
        }
    }
}

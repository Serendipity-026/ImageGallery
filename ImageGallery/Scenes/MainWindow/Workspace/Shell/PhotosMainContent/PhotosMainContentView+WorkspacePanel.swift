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
                        TextField(Copy.folderNamePlaceholder, text: Binding(
                            get: { model.grid.newFolderName }, set: { model.grid.newFolderName = $0 }
                        ))
                        .focused($isCreationFocused)
                        .onSubmit { confirmWorkspaceCreation() }
                        creationButtons
                    } else if model.grid.showingNewTagAlert {
                        Text(Copy.newTag).font(Typography.panelHeading)
                        TextField(Copy.tagNamePlaceholder, text: Binding(
                            get: { model.grid.newTagName }, set: { model.grid.newTagName = $0 }
                        ))
                        .focused($isCreationFocused)
                        .onSubmit { confirmWorkspaceCreation() }
                        creationButtons
                    } else {
                        searchPanelContent
                    }
                }
                .padding(Spacing.xl)
                .frame(width: showingSearch ? 460 : 360, alignment: .leading)
                .background(
                    Surface.overlayFill(.regularMaterial, reduceTransparency: reduceTransparency),
                    in: RoundedRectangle(cornerRadius: Radius.floating, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: Radius.floating, style: .continuous)
                        .strokeBorder(Surface.separator, lineWidth: increaseContrastOverride ? BorderWidth.standard : BorderWidth.hairline)
                        .allowsHitTesting(false)
                }
                .shadow(color: Elevation.elevated.color, radius: Elevation.elevated.radius, x: Elevation.elevated.x, y: Elevation.elevated.y)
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
        HStack {
            Spacer()
            Button(Copy.cancel) { dismissWorkspacePanel() }
                .keyboardShortcut(.cancelAction)
            Button(Copy.create) { confirmWorkspaceCreation() }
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

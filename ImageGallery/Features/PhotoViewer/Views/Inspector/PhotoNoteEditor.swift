//
//  PhotoNoteEditor.swift
//  ImageGallery
//
//  Right-side grouped inspector panel for the large-photo viewer.
//
//  视觉规范 (macOS Photos 真版):
//   - Viewer-owned trailing inspector stays inside the main window
//   - section header: secondary, semibold caption
//   - key-value row: label (caption) + value (body, monospacedDigit)
//   - 显隐: Viewer-owned floating-presentation state
//   - I 键 toggle
//
//  分组字段:
//   - 可编辑信息: note
//   - 基础信息: filename / capture date / dimensions / fileSize
//   - 文件位置: fileURL.path / parent folder name (如果有)
//   - 整理: tags / albums / rating are directly actionable
//

import SwiftData
import SwiftUI

/// A photo-scoped draft editor. The child identity changes with the selected
/// photo, so its disappearing instance can flush the prior photo before the
/// next draft is initialized.
struct PhotoNoteEditor: View {
    let photo: Photo
    @Binding var isEditingText: Bool
    let onCommit: (Photo, String) -> Bool

    @State private var draft: String
    @State private var committed: String
    @FocusState private var isFocused: Bool
    @State private var draftProtection: LibraryMutationPublication.DraftToken?

    init(
        photo: Photo,
        isEditingText: Binding<Bool>,
        onCommit: @escaping (Photo, String) -> Bool
    ) {
        self.photo = photo
        self._isEditingText = isEditingText
        self.onCommit = onCommit
        self._draft = State(initialValue: photo.note)
        self._committed = State(initialValue: photo.note)
    }

    var body: some View {
        TextField(Copy.inspectorNotePlaceholder, text: Binding(
            get: { draft },
            set: { draft = $0; updateDraftProtection() }
        ), axis: .vertical)
            .textFieldStyle(.plain)
            .font(Typography.panelFieldValue)
            .lineLimit(isFocused ? 3...6 : 1...1)
            .padding(.horizontal, Spacing.sm)
            .padding(.vertical, Spacing.sm)
            .frame(maxWidth: .infinity, minHeight: isFocused ? 72 : 28, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: Radius.sm, style: .continuous)
                    .fill(Color(nsColor: .textBackgroundColor).opacity(0.55))
            )
            .overlay {
                RoundedRectangle(cornerRadius: Radius.sm, style: .continuous)
                    .strokeBorder(
                        isFocused ? Color.accentColor.opacity(0.9) : Surface.textPrimary.opacity(0.12),
                        lineWidth: isFocused ? 1.5 : 1
                    )
            }
            .focused($isFocused)
            .accessibilityLabel(Copy.inspectorLabelNote)
            .accessibilityHint(Copy.inspectorNoteAccessibilityHint)
            .accessibilityIdentifier("photoInfoNoteEditor")
            .task(id: draft) {
                guard draft != committed else { return }
                do {
                    try await Task.sleep(for: .milliseconds(650))
                } catch {
                    return
                }
                guard !Task.isCancelled else { return }
                commitDraft()
            }
            .onChange(of: isFocused) { _, focused in
                isEditingText = focused
                if !focused { commitDraft() }
            }
            .onChange(of: photo.note) { _, persistedValue in
                guard persistedValue != committed else { return }
                // An undo or another committed edit must also update a
                // focused editor when it has no newer local draft. Otherwise
                // blur/disappearance would save the stale text back again.
                let hasUncommittedDraft = draft != committed
                committed = persistedValue
                if !isFocused || !hasUncommittedDraft {
                    draft = persistedValue
                }
                updateDraftProtection()
            }
            .onDisappear {
                isEditingText = false
                commitDraft()
                draftProtection?.end()
                draftProtection = nil
            }
    }

    private func commitDraft() {
        guard draft != committed else { return }
        let candidate = draft
        if onCommit(photo, candidate) {
            committed = candidate
        } else {
            draft = committed
        }
        updateDraftProtection()
    }

    private func updateDraftProtection() {
        if draft != committed {
            // AppKit-hosted panels need not inherit SwiftData's environment.
            // Use the edited model's actual context, not a default container.
            if draftProtection == nil, let context = photo.modelContext {
                draftProtection = LibraryMutationPublication.beginDraft(affecting: [photo.id], in: context)
            }
        } else {
            draftProtection?.end()
            draftProtection = nil
        }
    }
}

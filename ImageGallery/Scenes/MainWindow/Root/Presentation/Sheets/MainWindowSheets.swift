//
//  MainWindowSheets.swift
//  ImageGallery
//
//  Sheet modifiers used by the main window: batch rename, sharing, markup,
//  and smart-folder creation. AppKit stays imported here for
//  NSSharingServicePicker bridging.
//

import SwiftUI
import AppKit

extension View {
    @MainActor
    func mainWindowSheets(_ configuration: MainWindowSheetsConfiguration) -> some View {
        self
            .batchRenameSheet(
                model: configuration.model,
                selection: configuration.selection,
                visiblePhotos: configuration.visiblePhotos,
                showingBatchRename: configuration.showingBatchRename
            )
            .smartFolderCreateSheet(
                model: configuration.model,
                showingSheet: configuration.showingNewSmartFolder,
                pendingFilter: configuration.pendingSmartFolderFilter
            )
            .captureDateEditorSheet(
                model: configuration.model,
                showingSheet: configuration.showingCaptureDateEditor
            )
            .shareSheet(model: configuration.model)
    }
}

extension View {
    @MainActor
    func captureDateEditorSheet(
        model: ContentViewModel,
        showingSheet: Binding<Bool>
    ) -> some View {
        sheet(isPresented: showingSheet) {
            CaptureDateEditorSheet(
                photos: model.grid.selectedPhotosInVisible,
                initialDate: model.grid.captureDateDraft,
                onApply: { photos, date in
                    model.grid.metadataEditor.updateCaptureDate(
                        for: photos,
                        to: date
                    )
                }
            )
        }
    }
}

extension View {
    @MainActor
    func batchRenameSheet(
        model: ContentViewModel,
        selection: SelectionState,
        visiblePhotos: [Photo],
        showingBatchRename: Binding<Bool>
    ) -> some View {
        self
            .sheet(isPresented: showingBatchRename) {
                let selectedPhotos = visiblePhotos.filter { selection.selectedIDs.contains($0.id) }
                BatchRenameSheet(
                    photos: selectedPhotos,
                    onApply: { photos, template in
                        model.grid.assetEditor.batchRename(photos: photos, template: template)
                    }
                )
            }
    }
}

extension View {
    @MainActor
    func shareSheet(model: ContentViewModel) -> some View {
        self
            .sheet(isPresented: bindable(
                model.grid.sharingURLs != nil,
                onDismiss: { model.grid.sharingURLs = nil }
            )) {
                if let urls = model.grid.sharingURLs, !urls.isEmpty {
                    SharePickerView(urls: urls)
                        .frame(minWidth: 400, minHeight: 300)
                }
            }
    }

    private func bindable(_ isPresent: Bool, onDismiss: @escaping () -> Void = {}) -> Binding<Bool> {
        Binding(
            get: { isPresent },
            set: { newValue in
                if !newValue { onDismiss() }
            }
        )
    }

    @MainActor
    func markupSheet(model: ContentViewModel, showingSheet: Binding<Bool>) -> some View {
        self.sheet(isPresented: showingSheet) {
            if let resolved = model.grid.resolvedSingle {
                MarkupSheet(photo: resolved.photo, model: model)
            } else {
                EmptyView()
            }
        }
    }
}

struct SharePickerView: NSViewControllerRepresentable {
    let urls: [URL]

    func makeNSViewController(context: Context) -> NSViewController {
        let controller = SharePickerController(urls: urls)
        return controller
    }

    func updateNSViewController(_ nsViewController: NSViewController, context: Context) {}

    final class SharePickerController: NSViewController {
        let urls: [URL]

        init(urls: [URL]) {
            self.urls = urls
            super.init(nibName: nil, bundle: nil)
        }

        required init?(coder: NSCoder) { fatalError() }

        override func loadView() {
            view = NSView(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        }

        override func viewDidAppear() {
            super.viewDidAppear()
            let picker = NSSharingServicePicker(items: urls)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                let view = self?.view ?? NSView()
                picker.show(relativeTo: NSRect(x: 200, y: 150, width: 1, height: 1), of: view, preferredEdge: .minY)
            }
        }
    }
}

extension View {
    @MainActor
    func smartFolderCreateSheet(
        model: ContentViewModel,
        showingSheet: Binding<Bool>,
        pendingFilter: FilterState
    ) -> some View {
        self
            .sheet(isPresented: showingSheet) {
                SmartFolderCreateSheet(
                    initialFilter: pendingFilter,
                    onSave: { name, iconName, filterState in
                        model.sidebarEditor.createSmartFolder(name: name, iconName: iconName, filterState: filterState)
                    }
                )
            }
    }
}

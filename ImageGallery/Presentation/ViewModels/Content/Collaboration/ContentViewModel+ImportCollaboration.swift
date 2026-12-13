//
//  ContentViewModel+ImportCollaboration.swift
//  ImageGallery
//
//  Main-window bindings supplied to the import submodel.
//

extension ContentViewModel {
    func configureImportCollaboration() {
        importVM.dependencies = ImportViewModel.Dependencies(
            context: .init(
                modelContext: { [weak self] in self?.modelContext },
                currentFolder: { [weak self] in self?.grid.currentFolder }
            ),
            feedback: .init(
                presentError: GalleryErrorSink { [weak self] error in self?.present(error) },
                enqueueToast: ToastSink { [weak self] message, type, duration, undoAction, coalescingKey in
                    self?.enqueueToast(
                        message,
                        type: type,
                        duration: duration,
                        undoAction: undoAction,
                        coalescingKey: coalescingKey
                    )
                }
            )
        )
    }
}

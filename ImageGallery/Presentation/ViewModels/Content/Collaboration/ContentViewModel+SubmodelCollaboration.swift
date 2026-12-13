//
//  ContentViewModel+SubmodelCollaboration.swift
//  ImageGallery
//
//  Composition root for main-window grid and import collaboration boundaries.
//

extension ContentViewModel {
    /// Supplies every submodel boundary after all owned models are initialized.
    func configureSubmodelCollaboration() {
        configureGridCollaboration()
        configureImportCollaboration()
    }
}

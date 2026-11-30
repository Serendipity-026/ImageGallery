//
//  ContentView+Bindings.swift
//  ImageGallery
//
//  Bindable helpers shared by ContentView extension files.
//

import SwiftUI

extension ContentView {
    var bindableModel: Bindable<ContentViewModel> { Bindable(model) }
    var bindableGrid: Bindable<GridViewModel> { Bindable(model.grid) }

    var showingDuplicateCheck: Binding<Bool> {
        Binding(
            get: { model.importVM.importDuplicateCheck != nil },
            set: { if !$0 { model.importVM.importDuplicateCheck = nil } }
        )
    }
}

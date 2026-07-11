import AppKit
import SwiftUI

struct PhotosToolbarSearchField: NSViewRepresentable {
    @Binding var searchText: String
    let onSearchSubmit: (String) -> Void

    func makeNSView(context: Context) -> NSSearchField {
        let field = NSSearchField()
        field.placeholderString = "搜索 #标签 @文件夹 rating:>=4"
        field.toolTip = "搜索 #标签、@文件夹、rating:>=4 或普通文本"
        field.delegate = context.coordinator
        field.target = context.coordinator
        field.action = #selector(Coordinator.submitSearch(_:))
        field.controlSize = .regular
        field.translatesAutoresizingMaskIntoConstraints = false
        field.widthAnchor.constraint(equalToConstant: 320).isActive = true
        return field
    }

    func updateNSView(_ nsView: NSSearchField, context: Context) {
        if nsView.stringValue != searchText {
            nsView.stringValue = searchText
        }
        context.coordinator.searchText = $searchText
        context.coordinator.onSearchSubmit = onSearchSubmit
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(searchText: $searchText, onSearchSubmit: onSearchSubmit)
    }

    final class Coordinator: NSObject, NSSearchFieldDelegate {
        var searchText: Binding<String>
        var onSearchSubmit: (String) -> Void

        init(searchText: Binding<String>, onSearchSubmit: @escaping (String) -> Void) {
            self.searchText = searchText
            self.onSearchSubmit = onSearchSubmit
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSSearchField else { return }
            searchText.wrappedValue = field.stringValue
            if field.stringValue.isEmpty {
                onSearchSubmit("")
            }
        }

        @objc func submitSearch(_ sender: NSSearchField) {
            searchText.wrappedValue = sender.stringValue
            onSearchSubmit(sender.stringValue)
        }
    }
}

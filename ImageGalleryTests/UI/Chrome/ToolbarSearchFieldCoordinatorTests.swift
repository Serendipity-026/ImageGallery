import AppKit
import SwiftUI
import Testing
@testable import ImageGallery

@Suite("Toolbar search field coordinator")
@MainActor
struct ToolbarSearchFieldCoordinatorTests {
    @Test func escapeClearsThenReleasesFocus() {
        var text = "query"
        var isFocused = true
        let parent = ToolbarSearchField(
            text: Binding(get: { text }, set: { text = $0 }),
            isFocused: Binding(get: { isFocused }, set: { isFocused = $0 }),
            onSubmit: {}
        )
        let coordinator = parent.makeCoordinator()
        let field = NSSearchField()
        let editor = NSTextView()
        field.stringValue = text

        let cleared = coordinator.control(
            field,
            textView: editor,
            doCommandBy: #selector(NSResponder.cancelOperation(_:))
        )
        #expect(cleared)
        #expect(field.stringValue.isEmpty)
        #expect(text.isEmpty)
        #expect(isFocused)

        let released = coordinator.control(
            field,
            textView: editor,
            doCommandBy: #selector(NSResponder.cancelOperation(_:))
        )
        #expect(released)
        #expect(!isFocused)
    }

    @Test func unrelatedEditorCommandFallsThrough() {
        var text = "query"
        var isFocused = true
        let parent = ToolbarSearchField(
            text: Binding(get: { text }, set: { text = $0 }),
            isFocused: Binding(get: { isFocused }, set: { isFocused = $0 }),
            onSubmit: {}
        )
        let coordinator = parent.makeCoordinator()
        let field = NSSearchField()

        let handled = coordinator.control(
            field,
            textView: NSTextView(),
            doCommandBy: #selector(NSResponder.deleteBackward(_:))
        )
        #expect(!handled)
        #expect(text == "query")
        #expect(isFocused)
    }

    @Test func returnSubmitsExactlyOnce() {
        var submitted = 0
        let parent = ToolbarSearchField(
            text: .constant("query"),
            isFocused: .constant(true),
            onSubmit: { submitted += 1 }
        )
        let handled = parent.makeCoordinator().control(
            NSSearchField(),
            textView: NSTextView(),
            doCommandBy: #selector(NSResponder.insertNewline(_:))
        )
        #expect(handled)
        #expect(submitted == 1)
    }
}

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
            isComposing: .constant(false),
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
            isComposing: .constant(false),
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
            isComposing: .constant(false),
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

    private final class Field: NSSearchField {
        let editor = NSTextView()
        override func currentEditor() -> NSText? { editor }
    }

    @Test func markedRangeSurvivesRefreshAndOwnsCommandsUntilCommit() {
        var query = "图"
        var composing = false
        var actions = [String]()
        let search = ToolbarSearchField(
            text: Binding(get: { query }, set: { query = $0 }),
            isFocused: .constant(true),
            isComposing: Binding(get: { composing }, set: { composing = $0 }),
            onSubmit: { actions.append("submit") },
            onCancelEmpty: { actions.append("cancel") },
            onMoveSuggestion: { actions.append(String($0)); return true }
        )
        let coordinator = search.makeCoordinator()
        let field = Field()
        let editor = field.editor
        editor.string = query
        editor.setMarkedText("ku", selectedRange: NSRange(location: 2, length: 0),
                             replacementRange: NSRange(location: 1, length: 0))
        let change = Notification(name: NSControl.textDidChangeNotification, object: field)
        coordinator.controlTextDidChange(change)
        #expect(composing)
        #expect(query == "图")
        let selection = editor.selectedRange()
        coordinator.synchronize(field)
        #expect(field.stringValue == "图ku")
        #expect(editor.string == "图ku")
        #expect(editor.selectedRange() == selection)
        for command in [#selector(NSResponder.moveDown(_:)), #selector(NSResponder.moveUp(_:)),
                        #selector(NSResponder.insertNewline(_:)), #selector(NSResponder.cancelOperation(_:))] {
            let handled = coordinator.control(field, textView: editor, doCommandBy: command)
            #expect(!handled)
        }
        #expect(actions.isEmpty)
        editor.insertText("库", replacementRange: editor.markedRange())
        coordinator.controlTextDidChange(change)
        #expect(!composing)
        #expect(query == "图库")
        coordinator.synchronize(field)
        #expect(field.stringValue == "图库")
        _ = coordinator.control(field, textView: editor, doCommandBy: #selector(NSResponder.insertNewline(_:)))
        #expect(actions == ["submit"])
    }
}

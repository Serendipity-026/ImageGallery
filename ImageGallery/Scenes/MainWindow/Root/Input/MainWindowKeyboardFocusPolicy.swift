//
//  MainWindowKeyboardFocusPolicy.swift
//  ImageGallery
//
//  The photo surfaces yield keyboard shortcuts whenever an AppKit text
//  responder owns input. This covers SwiftUI fields, DatePicker's field
//  editor, and the Viewer inspector without giving either surface separate
//  focus state to maintain.
//

import AppKit

@MainActor
enum MainWindowKeyboardFocusPolicy {
    static var isTextInputActive: Bool {
        isTextInputResponder(NSApp.keyWindow?.firstResponder)
    }

    /// The outer grid can receive arrow events before a toolbar slider.
    static var controlOwnsArrowKeys: Bool {
        let responder = NSApp.keyWindow?.firstResponder
        return isTextInputResponder(responder) || responder is ContinuousSliderControl
    }

    static func isTextInputResponder(_ responder: NSResponder?) -> Bool {
        responder is NSTextView || responder is NSTextField
    }
}

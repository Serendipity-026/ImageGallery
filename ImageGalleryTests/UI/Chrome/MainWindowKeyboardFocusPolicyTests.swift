//
//  MainWindowKeyboardFocusPolicyTests.swift
//  ImageGalleryTests
//

import AppKit
import Testing
@testable import ImageGallery

@MainActor
struct MainWindowKeyboardFocusPolicyTests {
    @Test func nativeTextRespondersKeepPhotoShortcutsOutOfTheWay() {
        #expect(MainWindowKeyboardFocusPolicy.isTextInputResponder(NSTextField()))
        #expect(MainWindowKeyboardFocusPolicy.isTextInputResponder(NSSearchField()))
        #expect(MainWindowKeyboardFocusPolicy.isTextInputResponder(NSTextView()))
    }

    @Test func nonTextRespondersLeavePhotoShortcutsAvailable() {
        #expect(!MainWindowKeyboardFocusPolicy.isTextInputResponder(NSButton()))
        #expect(!MainWindowKeyboardFocusPolicy.isTextInputResponder(nil))
    }
}

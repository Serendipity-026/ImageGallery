//
//  SheetActionStyle.swift
//  ImageGallery
//
//  Shared native hierarchy for the action row at the bottom of app sheets.
//

import SwiftUI

private struct SheetPrimaryActionModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .buttonStyle(.borderedProminent)
            .controlSize(.regular)
    }
}

private struct SheetSecondaryActionModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .buttonStyle(.bordered)
            .controlSize(.regular)
    }
}

private struct SheetDestructiveActionModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .buttonStyle(.borderedProminent)
            .controlSize(.regular)
    }
}

extension View {
    /// The one non-destructive committing action in a sheet.
    func sheetPrimaryActionStyle() -> some View {
        modifier(SheetPrimaryActionModifier())
            .tint(Surface.controlAccent)
    }

    /// A neutral dismiss or supporting action in a sheet footer.
    func sheetSecondaryActionStyle() -> some View {
        modifier(SheetSecondaryActionModifier())
    }

    /// A destructive commit in a sheet. Pair this with `.destructive` so
    /// macOS preserves the semantic warning treatment for the action.
    func sheetDestructiveActionStyle() -> some View {
        modifier(SheetDestructiveActionModifier())
    }
}

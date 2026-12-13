//
//  DocumentPreviewView.swift
//  ImageGallery
//
//  The document half of the immersive viewer: an embedded Quick Look preview
//  inside the same chrome that presents photographs.
//

import AppKit
import QuickLookUI
import SwiftUI

/// Embeds a Quick Look preview in the viewer canvas.
///
/// A document opens in the existing viewer rather than in a floating Quick
/// Look panel, so the toolbar, sidebar, filmstrip, inspector, and navigation
/// keys stay identical to the photograph viewer. Quick Look already renders
/// PDF, Office, Markdown, and plain-text files; the preview only has to host it.
struct DocumentPreviewView: NSViewRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSView {
        guard let preview = QLPreviewView(frame: .zero, style: .normal) else {
            // Quick Look could not create a preview host. The viewer keeps its
            // chrome and the document can still be opened externally, so an
            // empty canvas is preferable to crashing or showing stale content.
            return NSView(frame: .zero)
        }
        preview.autostarts = true
        preview.shouldCloseWithWindow = false
        // A document page is paper: it stays light on the dark viewer canvas
        // instead of following the app's dark appearance, the way Preview
        // keeps its pages white in dark mode.
        preview.appearance = NSAppearance(named: .aqua)
        preview.previewItem = url as NSURL
        context.coordinator.preview = preview
        context.coordinator.loadedURL = url
        return preview
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        guard let preview = context.coordinator.preview,
              context.coordinator.loadedURL != url
        else { return }
        context.coordinator.loadedURL = url
        preview.previewItem = url as NSURL
    }

    final class Coordinator {
        var preview: QLPreviewView?
        var loadedURL: URL?
    }
}

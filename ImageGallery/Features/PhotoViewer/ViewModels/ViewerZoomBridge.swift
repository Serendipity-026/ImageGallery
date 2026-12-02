//
//  ViewerZoomBridge.swift
//  ImageGallery
//
//  Shared zoom value for the window toolbar. PhotoDetailView owns the real
//  ZoomState; the toolbar only reads the current scale and asks the viewer to
//  apply a new one, so the slider stays correct after wheel/pinch zoom too.
//

import Combine
import SwiftUI

@MainActor
final class ViewerZoomBridge: ObservableObject {
    /// 1×–8×, mirrored from the viewer's display scale.
    @Published var scale: Double = 1
    /// Installed by PhotoDetailView while a photo is on screen.
    var applyScale: ((Double) -> Void)?
}

private struct ViewerZoomBridgeKey: EnvironmentKey {
    static let defaultValue: ViewerZoomBridge? = nil
}

extension EnvironmentValues {
    var viewerZoomBridge: ViewerZoomBridge? {
        get { self[ViewerZoomBridgeKey.self] }
        set { self[ViewerZoomBridgeKey.self] = newValue }
    }
}

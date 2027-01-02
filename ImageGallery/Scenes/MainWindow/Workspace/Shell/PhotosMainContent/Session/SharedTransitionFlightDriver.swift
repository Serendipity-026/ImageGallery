//
//  SharedTransitionFlightDriver.swift
//  ImageGallery
//
//  Drives one forward shared-element flight: wait for the destination,
//  animate the cover, and hand off to the live document or the final image.
//  The view keeps ownership of its state and provides accessors so this
//  driver stays a stateless helper per flight.
//

import Foundation
import CoreGraphics

@MainActor
struct SharedTransitionFlightDriver {
    let transition: PhotoViewerTransitionState
    let currentFlightProgress: () -> CGFloat
    let isVideo: () -> Bool
    let isImmersiveDocument: () -> Bool
    let driveProgress: (TimeInterval, (CGFloat) -> Void) async -> Void
    let setFlightProgress: (CGFloat) -> Void
    let setOverlayOpacity: (Double) -> Void
    let setViewerOpacity: (Double) -> Void
    let resetTransitionAnimation: () -> Void

    func run() async {
        await waitForDestination()
        guard !Task.isCancelled else { return }
        guard transition.hasDestination else {
            await dissolveWithoutDestination()
            return
        }
        await flyToDestination()
    }

    /// Waits for the viewer to publish its landing rectangle. Empty or
    /// unreadable documents never publish one, so stop on load failure too.
    private func waitForDestination() async {
        var waited = 0
        while !transition.hasDestination, !transition.destinationLoadFailed, waited < 30 {
            guard !Task.isCancelled else { return }
            try? await Task.sleep(nanoseconds: 16_000_000)
            waited += 1
        }
    }

    /// No destination arrived: fade the cover out and let the loaded state take over.
    private func dissolveWithoutDestination() async {
        transition.finish()
        setOverlayOpacity(0)
        setViewerOpacity(1)
        try? await Task.sleep(nanoseconds: 120_000_000)
        guard !Task.isCancelled else { return }
        transition.reset()
        resetTransitionAnimation()
    }

    private func flyToDestination() async {
        let start = currentFlightProgress()
        // A return interrupted by Return continues from the visible frame.
        await driveProgress(PhotoViewerTransitionState.duration * (1 - start)) { t in
            setFlightProgress(start + (1 - start) * t)
            #if DEBUG
            if AppRuntimeEnvironment.isUITesting() { transition.uiTestRecordFrame(t) }
            #endif
        }
        guard !Task.isCancelled else { return }
        let video = isVideo()
        if video || isImmersiveDocument() {
            await handOffToLiveDocument(video: video)
        } else {
            await handOffToFinalImage()
        }
    }

    /// Reveals the mounted reader underneath the cover. Video and documents
    /// wait for the live canvas to paint, then fade the cover out.
    private func handOffToLiveDocument(video: Bool) async {
        transition.finish()
        setViewerOpacity(1)
        for _ in 0..<16 {
            if video || transition.documentPainted { break }
            try? await Task.sleep(for: .milliseconds(16))
            guard !Task.isCancelled else { return }
        }
        await driveProgress(MotionTiming.documentHandoff) { t in
            setOverlayOpacity(1 - t)
        }
        guard !Task.isCancelled else { return }
        setOverlayOpacity(0)
        transition.settle()
    }

    /// Waits for the final image, lets the viewer paint one full frame under
    /// the opaque cover, then fades the cover out. Both geometries are kept
    /// for the reverse flight.
    private func handOffToFinalImage() async {
        var waitedImage = 0
        while transition.destinationImage == nil,
              !transition.destinationLoadFailed, waitedImage < 1875 {
            guard !Task.isCancelled else { return }
            try? await Task.sleep(nanoseconds: 16_000_000)
            waitedImage += 1
        }
        guard !Task.isCancelled else { return }
        transition.finish()
        setViewerOpacity(1)
        try? await Task.sleep(nanoseconds: 32_000_000)
        guard !Task.isCancelled else { return }
        await driveProgress(MotionTiming.imageHandoff) { t in
            setOverlayOpacity(1 - t)
        }
        guard !Task.isCancelled else { return }
        setOverlayOpacity(0)
        transition.settle()
    }
}

import AVFoundation
import SwiftUI
import VideoToolbox

/// The layer knows when the first frame can actually be shown. Item readiness
/// alone can precede that point by several display passes.
@MainActor @Observable
final class VideoDisplayState {
    private(set) var ready = false
    @ObservationIgnored private weak var layer: AVPlayerLayer?
    @ObservationIgnored private var observation: NSKeyValueObservation?

    func attach(_ layer: AVPlayerLayer) {
        self.layer = layer
        observation = layer.observe(\.isReadyForDisplay, options: [.initial, .new]) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                guard let self, self.layer?.isReadyForDisplay == true else { return }
                // Once revealed, a seek or a buffer stall must never restore the poster.
                ready = true
                observation = nil
            }
        }
    }

    /// Render once from the displayed buffer. A lazy NSCIImageRep would keep
    /// the decoder surface alive and rasterize it during the first grid update.
    func returnFrame(transform: CGAffineTransform) -> NSImage? {
        guard ready, let layer, layer.isReadyForDisplay else { return nil }
        let metrics = PerformanceMetricsRecorder.shared
        metrics.sampleGridMemory("videoCaptureStart")
        defer { metrics.sampleGridMemory("videoCaptureEnd") }
        layer.player?.pause()
        metrics.sampleGridMemory("videoPaused")
        guard let buffer = layer.displayedPixelBuffer() else { return nil }
        metrics.sampleGridMemory("videoBuffer")
        let image = Self.transitionImage(buffer, transform: transform)
        metrics.sampleGridMemory(image == nil ? "videoFallback" : "videoFrameReady")
        return image
    }

    static func transitionImage(_ source: CVPixelBuffer, transform: CGAffineTransform) -> NSImage? {
        let width = CVPixelBufferGetWidth(source)
        let height = CVPixelBufferGetHeight(source)
        let scale = min(1, 1920 / Double(max(width, height)))
        let w = max(1, Int((Double(width) * scale).rounded()))
        let h = max(1, Int((Double(height) * scale).rounded()))

        // Convert and downsample in one pass. Only the bounded BGRA copy
        // survives teardown, even for a paused 4K HEVC frame.
        var output: CVPixelBuffer?
        var transfer: VTPixelTransferSession?
        let attributes = [kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary] as CFDictionary
        guard CVPixelBufferCreate(nil, w, h, kCVPixelFormatType_32BGRA, attributes, &output) == kCVReturnSuccess,
              let output,
              VTPixelTransferSessionCreate(allocator: nil, pixelTransferSessionOut: &transfer) == noErr,
              let transfer else { return nil }
        defer { VTPixelTransferSessionInvalidate(transfer) }
        var bitmap: CGImage?
        guard VTPixelTransferSessionTransferImage(transfer, from: source, to: output) == noErr,
              VTCreateCGImageFromCVPixelBuffer(output, options: nil, imageOut: &bitmap) == noErr,
              let bitmap else { return nil }

        let orientation = CGAffineTransform(a: transform.a, b: -transform.b,
            c: -transform.c, d: transform.d, tx: 0, ty: 0)
        let rect = CGRect(x: 0, y: 0, width: w, height: h)
        if orientation.isIdentity { return NSImage(cgImage: bitmap, size: rect.size) }
        let bounds = rect.applying(orientation).integral
        guard !bounds.isEmpty, bounds.width <= 1920, bounds.height <= 1920,
              let context = CGContext(data: nil, width: Int(bounds.width), height: Int(bounds.height),
                  bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        context.translateBy(x: -bounds.minX, y: -bounds.minY)
        context.concatenate(orientation)
        context.draw(bitmap, in: rect)
        guard let rotated = context.makeImage() else { return nil }
        return NSImage(cgImage: rotated, size: bounds.size)
    }
}

struct VideoPlaybackStage: View {
    let session: MediaPlaybackSession
    let photoID: UUID
    let url: URL
    let title: String
    let display: VideoDisplayState
    @State private var cachedCover: NSImage?
    @Environment(PhotoViewerTransitionState.self) private var transition: PhotoViewerTransitionState?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var cover: NSImage? {
        if let source = transition?.source, source.photoID == photoID { return source.image }
        return cachedCover
    }

    var body: some View {
        ZStack {
            MediaPlayerLayerView(player: session.player, display: display)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(title))
                .accessibilityIdentifier(display.ready ? "videoPresentedFrame" : "videoPendingFrame")
            if !display.ready, session.phase != .failed, let cover {
                Image(nsImage: cover)
                    .resizable().scaledToFit()
                    .accessibilityIdentifier("videoLoadingCover")
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(Animations.resolved(Animations.imageReveal, reduceMotion: reduceMotion), value: display.ready)
        .onAppear {
            cachedCover = ThumbnailCache.shared.bestAvailablePreview(url: url, targetPixelSize: 8192)
        }
        .background {
            if let transition, transition.source?.photoID == photoID, let size = session.fileInfo?.size ?? cover?.size,
               size.width > 0, size.height > 0 {
                GeometryReader { proxy in
                    let frame = AVMakeRect(aspectRatio: size, insideRect: proxy.frame(in: .global))
                    Color.clear.onChange(of: frame, initial: true) {
                        guard frame.width > 1, frame.height > 1 else { return }
                        transition.publishDocument(frame, photoID: photoID) { [weak display = display, weak session = session] in
                            guard let session else { return nil }
                            return display?.returnFrame(transform: session.videoTransform)
                        }
                    }
                }
            }
        }
    }
}

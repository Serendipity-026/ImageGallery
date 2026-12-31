//
//  NativePhotoGridScrollView.swift
//  ImageGallery
//
//  Scroll view used by the photo grid: panel-anchor tracking during sidebar
//  transitions and the isolated frame-sweep performance fixture.
//

import AppKit

@MainActor
final class NativePhotoGridScrollView: NSScrollView {
    private var sweep: GridFrameSweep?

    func measureScrollingIfRequested() {
        guard PerformanceMetricsRecorder.shared.gridSweepRequested, sweep == nil else { return }
        let probe = GridFrameSweep()
        sweep = probe
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self, window != nil else { return }
            probe.start(self)
        }
    }

    private var panelAnchor: NativeGridPanelAnchor?
    private var trackingPanel = false
    private(set) var lastWheelTime: ContinuousClock.Instant?

    func capturePanelAnchor() {
        guard let layout = (documentView as? NSCollectionView)?.collectionViewLayout as? NativePhotoGridFlowLayout,
              let columns = layout.resolvedColumnCount else { return }
        let y = contentView.bounds.minY
        let stride = layout.itemSize.height + layout.minimumLineSpacing
        if panelAnchor?.matches(y: y, columns: columns) != true {
            panelAnchor = NativeGridPanelAnchor(y: y, inset: layout.sectionInset.top, stride: stride, columns: columns)
        }
        trackingPanel = true
    }

    func finishPanelTransition() {
        trackingPanel = false
    }

    func clearPanelAnchor() {
        panelAnchor = nil
        trackingPanel = false
    }

    override func scrollWheel(with event: NSEvent) {
        lastWheelTime = .now
        clearPanelAnchor()
        super.scrollWheel(with: event)
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        // Keep resize updates outside `tile()`: invalidating collection layout
        // while AppKit is tiling the clip view can recursively re-enter window
        // layout during state restoration.
        updateGridItemSize(forViewportWidth: contentSize.width)
    }

    override func layout() {
        super.layout()
        updateGridItemSize(forViewportWidth: contentSize.width)
    }

    private func updateGridItemSize(forViewportWidth width: CGFloat) {
        guard let collectionView = documentView as? NSCollectionView,
              let layout = collectionView.collectionViewLayout as? NativePhotoGridFlowLayout else {
            return
        }
        if layout.updateItemSize(forViewportWidth: width) {
            layout.invalidateLayout()
        }
        // Keep the same fractional row through all frames of the resize.
        guard trackingPanel, let panelAnchor, panelAnchor.columns == layout.resolvedColumnCount else { return }
        let stride = layout.itemSize.height + layout.minimumLineSpacing
        let y = panelAnchor.origin(stride: stride, inset: layout.sectionInset.top)
        let clip = contentView
        var bounds = clip.bounds
        bounds.origin.y = y
        let point = clip.constrainBoundsRect(bounds).origin
        self.panelAnchor?.lastOrigin = point.y
        guard abs(point.y - clip.bounds.minY) >= 0.5 else { return }
        clip.scroll(to: point)
        reflectScrolledClipView(clip)
    }
}

/// Isolated Release fixtures only. Drive the real clip view at display-link
/// cadence, without repeated accessibility queries between individual steps.
@MainActor
private final class GridFrameSweep: NSObject {
    private weak var scrollView: NativePhotoGridScrollView?
    private var step = 0
    private var previous: UInt64?
    private var origin = CGPoint.zero

    func start(_ scrollView: NativePhotoGridScrollView) {
        self.scrollView = scrollView
        origin = scrollView.contentView.bounds.origin
        let link = scrollView.displayLink(target: self, selector: #selector(tick(_:)))
        link.add(to: .main, forMode: .common)
    }

    @objc private func tick(_ link: CADisplayLink) {
        let recorder = PerformanceMetricsRecorder.shared
        guard let scrollView, scrollView.window != nil else {
            link.invalidate()
            recorder.setGridSweepActive(false)
            return
        }
        let now = DispatchTime.now().uptimeNanoseconds
        if let previous { recorder.recordFrameGap(now - previous) }
        else { recorder.setGridSweepActive(true) }
        previous = now
        let clip = scrollView.contentView
        if step.isMultiple(of: 10) { recorder.sampleGridMemory("sweep-\(step)") }
        if step == 240 {
            link.invalidate()
            recorder.setGridSweepActive(false)
            if abs(clip.bounds.minY - origin.y) < 1 {
                scrollView.setAccessibilityIdentifier("nativePhotoGridSweepComplete")
            }
            return
        }
        step += 1
        let target = origin.y + CGFloat(min(step, 240 - step)) * 96
        clip.scroll(to: CGPoint(x: origin.x, y: target))
        scrollView.reflectScrolledClipView(clip)
        if step == 120, abs(clip.bounds.minY - target) < 1 {
            recorder.recordEvent("GridSweepTurn")
        }
    }
}

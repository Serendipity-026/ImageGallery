//
//  PhotoViewerSharedTransitionGeometryTests.swift
//  ImageGalleryTests
//
//  共享元素转场的几何与状态机。转场本身要在真机上才看得见，但这两件事是纯逻辑：
//  坐标换算错了会飞偏，状态机错了会让上一张的图盖在新照片上。
//

import AppKit
import CoreGraphics
import Foundation
import SwiftUI
import Testing
@testable import ImageGallery

struct PhotoViewerSharedTransitionGeometryTests {
    @Test func pageFlightStartsCenteredAndEndsTopAlignedWithoutGutters() {
        let source = CGSize(width: 48, height: 48)
        let target = CGSize(width: 500, height: 320)
        for step in 0...10 {
            let t = CGFloat(step) / 10
            let frame = PhotoViewerTransitionGeometry.pageFrame(image: CGSize(width: 100, height: 150),
                source: source, target: target, fillsSource: true, progress: t)
            #expect(abs(frame.midX - (24 + 226 * t)) < 0.01)
            #expect(frame.minY <= 0)
            #expect(frame.maxY >= 48 + 272 * t)
            if step == 0 { #expect(frame.minY == -12) }
            if step == 10 { #expect(frame.minY == 0) }
        }
    }

    @Test func sharpViewportCoversTheMovingClipFromTheFirstBlendedFrame() {
        let image = CGSize(width: 420, height: 620)
        let target = CGSize(width: 670, height: 440)
        let source = CGSize(width: 70, height: 103)
        let landed = PhotoViewerTransitionGeometry.pageFrame(image: image, source: source,
            target: target, fillsSource: false, progress: 1)
        for step in 28...100 {
            let t = CGFloat(step) / 100
            let clip = PhotoViewerTransitionGeometry.lerp(CGRect(origin: .zero, size: source),
                CGRect(origin: .zero, size: target), t)
            let cover = PhotoViewerTransitionGeometry.pageFrame(image: image, source: source,
                target: target, fillsSource: false, progress: t)
            let opening = PhotoViewerTransitionGeometry.openingFrame(cover: cover, landed: landed,
                target: target, clip: clip.size, progress: t)
            let page = CGRect(origin: .zero, size: target)
            let visible = PhotoViewerTransitionGeometry.previewFrame(viewport: page, page: page,
                cover: opening, landedCover: landed)
            #expect(visible.insetBy(dx: -0.01, dy: -0.01).contains(clip))
        }
    }

    @Test func localRectFlipsScreenCoordinatesIntoTopLeftOrigin() {
        // 屏幕坐标原点在左下、y 向上；覆盖层的局部坐标原点在左上、y 向下。
        let container = CGRect(x: 100, y: 200, width: 800, height: 600)
        let source = CGRect(x: 140, y: 500, width: 120, height: 90)

        let local = PhotoViewerTransitionGeometry.localRect(for: source, inside: container)

        #expect(local.minX == 40)
        // 容器顶边在屏幕 y = 800，缩略图顶边在 590，差值就是离容器顶的距离
        #expect(local.minY == 210)
        #expect(local.width == 120)
        #expect(local.height == 90)
    }

    @Test func localRectIsZeroWithoutAMeasuredContainer() {
        // 覆盖层还没量出屏幕矩形时（首帧），宁可不出图，也不要飞到 (0,0)
        let local = PhotoViewerTransitionGeometry.localRect(
            for: CGRect(x: 10, y: 10, width: 20, height: 20),
            inside: .zero
        )
        #expect(local == .zero)
    }

    @Test func globalRectBecomesLocalBySubtractingTheOrigin() {
        let origin = CGPoint(x: 320, y: 140)
        let destination = CGRect(x: 400, y: 200, width: 600, height: 400)

        let local = PhotoViewerTransitionGeometry.localRect(forGlobal: destination, origin: origin)

        #expect(local.origin == CGPoint(x: 80, y: 60))
        #expect(local.size == CGSize(width: 600, height: 400))
    }

    @Test func aThumbnailOutsideTheViewerIsNotWorthAnimating() {
        let container = CGRect(x: 0, y: 0, width: 800, height: 600)
        // 滚出可视区域的缩略图：飞进来会从屏幕外划一道
        #expect(!PhotoViewerTransitionGeometry.isAnimatable(
            from: CGRect(x: 0, y: 900, width: 120, height: 90),
            inside: container
        ))
        // 还没有位图的空 cell
        #expect(!PhotoViewerTransitionGeometry.isAnimatable(
            from: CGRect(x: 0, y: 0, width: 0, height: 0),
            inside: container
        ))
        #expect(PhotoViewerTransitionGeometry.isAnimatable(
            from: CGRect(x: 40, y: 40, width: 120, height: 90),
            inside: container
        ))
    }
}

@MainActor
struct PhotoViewerSharedTransitionStateTests {
    @Test func paperHandoffNeverLeaksTheHiddenLayer() async throws {
        let rect = CGRect(x: 0, y: 0, width: 64, height: 80)
        func solid(_ gray: CGFloat) throws -> NSImage {
            let context = try #require(CGContext(data: nil, width: 64, height: 80, bitsPerComponent: 8,
                bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0))
            context.setFillColor(gray: gray, alpha: 1)
            context.fill(rect)
            return NSImage(cgImage: try #require(context.makeImage()), size: rect.size)
        }
        let id = UUID()
        let state = PhotoViewerTransitionState()
        let white = try solid(1)
        let cover = PhotoViewerTransitionSource(photoID: id, image: try solid(0), screenRect: rect, cornerRadius: 0)
        state.begin(cover)
        state.publishDocument(rect, photoID: id, viewport: rect) { white }
        state.offerOpeningPaper(white, viewport: rect, id: id, generation: state.generation)
        try await Task.sleep(for: .milliseconds(100))
        state.finish()
        // The reader matches the visible paper. Any gray during either
        // fade means the previously hidden layer has flashed through.
        for closing in [false, true] {
            if closing { state.settle(); state.reverse(); state.finish() }
            var levels: [Int] = []
            for step in 0...10 {
                let overlay = PhotoViewerSharedTransitionOverlay(state: state,
                    flightProgress: closing ? 0 : 1, overlayOpacity: Double(10 - step) / 10)
                let surface = overlay.flight(source: cover, start: rect, target: rect)
                    .frame(width: rect.width, height: rect.height)
                    .background(closing ? Color.black : Color.white)
                let cg = try #require(ImageRenderer(content: surface).cgImage)
                let bitmap = NSBitmapImageRep(cgImage: cg)
                let color = try #require(bitmap.colorAt(x: 32, y: 40)?.usingColorSpace(.sRGB))
                levels.append(Int((color.redComponent * 255).rounded()))
            }
            print("Document fade closing=\(closing) levels=\(levels)")
            #expect(levels.allSatisfy { closing ? $0 <= 1 : $0 >= 254 })
        }
    }

    @Test func openingPaperMatchesPageInsetsAndRejectsLateResults() throws {
        let state = PhotoViewerTransitionState()
        let id = UUID()
        let view = CGRect(x: 100, y: 50, width: 520, height: 400)
        let page = CGRect(x: 108, y: 54, width: 490, height: 396)
        let image = NSImage(size: view.size)
        state.begin(source(photoID: id))
        state.publishDocument(page, photoID: id, viewport: view, snapshot: nil)
        let generation = state.generation
        state.offerOpeningPaper(image, viewport: view, id: id, generation: generation - 1)
        state.offerOpeningPaper(image, viewport: page, id: id, generation: generation)
        #expect(state.openingPaper == nil)
        state.offerOpeningPaper(image, viewport: view, id: id, generation: generation)
        let preview = try #require(state.openingPaper)
        #expect(preview.image === image)
        #expect(preview.opacity(progress: 0) == 0)
        let cover = CGRect(x: 0, y: 0, width: 490, height: 700)
        let frame = PhotoViewerTransitionGeometry.previewFrame(viewport: view, page: page,
            cover: cover, landedCover: cover)
        let halfway = PhotoViewerTransitionGeometry.previewFrame(viewport: view, page: page,
            cover: CGRect(x: -12, y: -20, width: 245, height: 350), landedCover: cover)
        #expect(halfway == CGRect(x: -16, y: -22, width: 260, height: 200))
        #expect(frame == CGRect(x: -8, y: -4, width: 520, height: 400))
        state.finish()
        #expect(state.openingPaper != nil)
        state.settle()
        state.offerOpeningPaper(image, viewport: view, id: id, generation: generation)
        #expect(state.openingPaper == nil)
    }

    @Test func documentSnapshotIsDeferredUntilReturnAndScopedToOneFlight() {
        let state = PhotoViewerTransitionState()
        let id = UUID()
        let page = CGRect(x: 20, y: 50, width: 620, height: 430)
        let viewport = page.insetBy(dx: -5, dy: -3)
        let snapshot = NSImage(size: viewport.size)
        var captures = 0
        state.begin(source(photoID: id))
        let previous = state.generation
        state.publishDocument(page, photoID: id, viewport: viewport) {
            captures += 1
            return snapshot
        }
        state.publishDocument(.zero, photoID: UUID()) { nil }
        #expect(state.destinationGlobalRect == page)
        #expect(state.cropsDocument)
        #expect(captures == 0)
        state.finish()
        state.reverse()
        #expect(captures == 1)
        #expect(state.displayedImage === snapshot)
        #expect(state.destinationGlobalRect == viewport)
        #expect(!state.cropsDocument)
        state.reset()
        state.begin(source(photoID: id))
        state.markDocumentPainted(id, generation: previous)
        #expect(!state.documentPainted)
        #expect(!state.documentSnapshotAvailable)
    }

    @Test func returningPaperRevealsTheGridOnLandingCancellationAndReopen() {
        let state = PhotoViewerTransitionState()
        let id = UUID()
        let canvas = NSView()
        let rect = CGRect(x: 0, y: 0, width: 512, height: 724)
        for action in 0...2 {
            state.begin(source(photoID: id))
            state.publishDocument(rect, photoID: id, viewport: rect) { NSImage(size: rect.size) }
            state.finish()
            state.reverse(hiding: canvas)
            #expect(canvas.alphaValue == 0)
            switch action {
            case 0: state.finish()
            case 1: state.reset()
            default: #expect(state.resumeOpening(photoID: id))
            }
            #expect(canvas.alphaValue == 1)
        }
        state.begin(source(photoID: id))
        state.publishDocument(rect, photoID: id, viewport: rect) { nil }
        state.finish()
        state.reverse(hiding: canvas)
        #expect(canvas.alphaValue == 1)
    }

    @Test func reversingAResumedPaperKeepsTheViewportAndItsOriginalCover() {
        let state = PhotoViewerTransitionState()
        let id = UUID()
        let cover = source(photoID: id)
        let rect = CGRect(x: 90, y: 40, width: 512, height: 480)
        let slice = NSImage(size: rect.size)
        state.begin(cover)
        state.publishDocument(rect, photoID: id, viewport: rect) { slice }
        state.finish()
        state.reverse()
        #expect(state.coveredPaperID == id)
        #expect(state.resumeOpening(photoID: id))
        #expect(state.coveredPaperID == nil)
        state.publishDocument(rect.insetBy(dx: 10, dy: 10), photoID: id, viewport: rect) { nil }
        #expect(state.source?.image === cover.image)
        #expect(state.displayedImage === slice)
        #expect(state.usesPaperSnapshot && !state.cropsDocument)
        #expect(state.destinationGlobalRect == rect)
        state.reverse()
        #expect(state.coveredPaperID == id)
        #expect(state.displayedImage === slice)
        #expect(state.resumeOpening(photoID: id))
        state.finish()
        state.settle()
        #expect(!state.usesPaperSnapshot)
        #expect(state.displayedImage === cover.image)
        #expect(state.coveredPaperID == nil)
    }

    @Test func failedLoadOnlyUnblocksItsOwnTransition() {
        let state = PhotoViewerTransitionState()
        let id = UUID()
        state.begin(source(photoID: id))
        state.markDestinationLoadFailed(photoID: UUID())
        #expect(!state.destinationLoadFailed)
        state.markDestinationLoadFailed(photoID: id)
        #expect(state.destinationLoadFailed)
        state.begin(source(photoID: id))
        #expect(!state.destinationLoadFailed)
    }
    private func source(photoID: UUID) -> PhotoViewerTransitionSource {
        source(photoID: photoID, rect: CGRect(x: 10, y: 20, width: 40, height: 30))
    }

    private func source(
        photoID: UUID,
        rect: CGRect,
        cornerRadius: CGFloat = 6
    ) -> PhotoViewerTransitionSource {
        PhotoViewerTransitionSource(
            photoID: photoID,
            image: NSImage(size: CGSize(width: 40, height: 30)),
            screenRect: rect,
            cornerRadius: cornerRadius
        )
    }

    @Test func destinationIsAcceptedOnceAndOnlyForTheSamePhoto() {
        let state = PhotoViewerTransitionState()
        let photoID = UUID()
        state.begin(source(photoID: photoID))
        #expect(state.isActive)
        #expect(!state.hasDestination)

        let first = CGRect(x: 100, y: 100, width: 500, height: 400)
        state.publishDestination(first, image: nil, photoID: photoID)
        #expect(state.destinationGlobalRect == first)

        // 同一张照片的第二次发布（窗口尺寸抖动）不应该改写终点，
        // 否则飞机会在半路改道
        state.publishDestination(CGRect(x: 0, y: 0, width: 10, height: 10), image: nil, photoID: photoID)
        #expect(state.destinationGlobalRect == first)

        // 别的照片发布终点，与当前转场无关
        state.publishDestination(CGRect(x: 1, y: 1, width: 2, height: 2), image: nil, photoID: UUID())
        #expect(state.destinationGlobalRect == first)
    }

    @Test func anotherPhotoInvalidatesTheFlight() {
        // 查看器里翻页：上一张的位图必须立刻退场，不然会压在新照片上
        let state = PhotoViewerTransitionState()
        let first = UUID()
        state.begin(source(photoID: first))
        state.publishDestination(CGRect(x: 0, y: 0, width: 10, height: 10), image: nil, photoID: first)

        state.invalidate(ifNot: first)
        #expect(state.isActive)
        #expect(state.hasDestination)

        state.invalidate(ifNot: UUID())
        #expect(!state.isActive)
        #expect(!state.hasDestination)
    }

    @Test func reopeningDuringReturnPreservesTheVisibleFrameAndStartsANewDecode() {
        let state = PhotoViewerTransitionState()
        let id = UUID()
        let destination = CGRect(x: 50, y: 100, width: 500, height: 400)
        let image = NSImage(size: destination.size)
        state.begin(source(photoID: id))
        state.publishDestination(destination, image: image, photoID: id)
        state.settle()
        state.reverse()
        state.publishDestination(.zero, image: NSImage(), photoID: id)
        #expect(!state.resumeOpening(photoID: UUID()))
        #expect(state.isReversing)
        #expect(state.resumeOpening(photoID: id))
        #expect(state.isFlying && !state.isReversing)
        #expect(state.displayedImage === image)
        #expect(state.destinationGlobalRect == destination)
        #expect(state.destinationImage == nil)
        #expect(state.generation == 2)
        #expect(!state.resumeOpening(photoID: id))
    }

    @Test func reverseNeedsBothEndsMeasured() {
        let state = PhotoViewerTransitionState()
        let photoID = UUID()
        state.begin(source(photoID: photoID))
        // 终点还没量出来：退回不了，只能淡出
        state.reverse()
        #expect(!state.isReversing)

        state.publishDestination(CGRect(x: 0, y: 0, width: 10, height: 10), image: nil, photoID: photoID)
        state.reverse()
        #expect(state.isReversing)
    }

    @Test func theViewerYieldsToTheOverlayWhileFlying() {
        // 查看器在打开的那一刻就已经画好了整张大图。如果它同时可见，
        // 看到的就是「大图已经出现 + 一张小图叠在上面飞」——两个东西。
        let state = PhotoViewerTransitionState()
        #expect(!state.isFlying)

        state.begin(source(photoID: UUID()))
        #expect(state.isFlying)

        state.finish()
        #expect(!state.isFlying)
    }

    @Test func settleKeepsGeometrySoDismissCanFlyBack() {
        // 打开动画结束后如果连几何一起清掉，关闭时 `hasDestination` 就是 false，
        // 反向飞行永远不会启动 —— 之前正是这样，退出一直是硬切。
        let state = PhotoViewerTransitionState()
        let photoID = UUID()
        let destination = CGRect(x: 100, y: 100, width: 500, height: 400)
        state.begin(source(photoID: photoID))
        state.publishDestination(destination, image: nil, photoID: photoID)

        state.settle()
        #expect(state.hasDestination)
        #expect(state.destinationGlobalRect == destination)
        #expect(!state.isFlying)

        state.reverse()
        #expect(state.isReversing)
        // 从不可见接上时不能淡入，否则查看器消失的那一帧会空一下
        #expect(state.isReversing)
    }

    @Test func resetDiscardsGeometry() {
        // 换了照片或打开失败：留着旧矩形会让下一次飞行朝上一张的位置飞
        let state = PhotoViewerTransitionState()
        let photoID = UUID()
        state.begin(source(photoID: photoID))
        state.publishDestination(CGRect(x: 0, y: 0, width: 10, height: 10), image: nil, photoID: photoID)

        state.reset()
        #expect(!state.isActive)
        #expect(!state.hasDestination)
        #expect(!state.isReversing)
        #expect(!state.isFlying)
    }

    @Test func retargetFollowsTheThumbnailToItsCurrentPosition() {
        // 查看器开着的时候网格可能被滚动。用打开那一刻的矩形飞回去，
        // 图会落在别的格子上。
        let state = PhotoViewerTransitionState()
        let photoID = UUID()
        state.begin(source(photoID: photoID))
        state.publishDestination(CGRect(x: 100, y: 100, width: 400, height: 300), image: nil, photoID: photoID)
        state.settle()

        let moved = source(photoID: photoID, rect: CGRect(x: 300, y: 60, width: 40, height: 30))
        state.retarget(moved)
        #expect(state.source?.screenRect == moved.screenRect)

        // 别的照片无权改写这次转场的落点
        let other = source(photoID: UUID(), rect: CGRect(x: 0, y: 0, width: 1, height: 1))
        state.retarget(other)
        #expect(state.source?.screenRect == moved.screenRect)
    }

    @Test func theViewerMayRepublishAfterLandingButNotMidFlight() {
        // 起飞后窗口被缩放，大图矩形会变，关闭时要按变化后的位置起飞；
        // 但飞行途中改道比终点差几个点更显眼，所以那时不接受。
        let state = PhotoViewerTransitionState()
        let photoID = UUID()
        state.begin(source(photoID: photoID))

        let first = CGRect(x: 100, y: 100, width: 400, height: 300)
        state.publishDestination(first, image: nil, photoID: photoID)

        let resized = CGRect(x: 120, y: 90, width: 520, height: 380)
        state.publishDestination(resized, image: nil, photoID: photoID)
        #expect(state.destinationGlobalRect == first)

        state.settle()
        state.publishDestination(resized, image: nil, photoID: photoID)
        #expect(state.destinationGlobalRect == resized)
    }

    @Test func dissolveLeavesTheImageWhereItIs() {
        // 找不到落点时不能假装还能飞回去：留在原地淡出。
        let state = PhotoViewerTransitionState()
        let photoID = UUID()
        state.begin(source(photoID: photoID))
        state.publishDestination(CGRect(x: 0, y: 0, width: 10, height: 10), image: nil, photoID: photoID)
        state.settle()

        state.prepareDissolve()
        #expect(state.isDissolving)
        #expect(!state.isReversing)
        #expect(!state.isFlying)
    }

    @Test func theOverlayKeepsTheThumbnailUntilTheReturnFlight() {
        let state = PhotoViewerTransitionState()
        let photoID = UUID()
        state.begin(source(photoID: photoID))
        #expect(state.displayedImage === state.source?.image)

        let sharp = NSImage(size: CGSize(width: 4000, height: 3000))
        state.publishDestination(
            CGRect(x: 100, y: 100, width: 500, height: 400),
            image: sharp,
            photoID: photoID
        )
        #expect(state.displayedImage === state.source?.image)
        state.finish()
        state.reverse()
        #expect(state.displayedImage === sharp)
        // 缩略图仍留在 source 里，反向飞行时若查看器位图不可用还能退回
        #expect(state.source?.image !== sharp)
    }

    @Test func reversingDuringFlightKeepsTheCurrentBitmap() {
        let state = PhotoViewerTransitionState()
        let id = UUID()
        state.begin(source(photoID: id))
        let sharp = NSImage(size: CGSize(width: 100, height: 100))
        state.publishDestination(CGRect(x: 0, y: 0, width: 100, height: 100), image: sharp, photoID: id)
        let original = state.source?.image
        state.retarget(source(photoID: id))
        #expect(state.source?.image === original)
        state.reverse()
        #expect(state.displayedImage === state.source?.image)
    }

    @Test func theViewerBitmapIsNotAcceptedForAnotherPhoto() {
        // 别的照片解码出来的位图，不许染指这次转场：否则会看到 A 的图落在 B 的框里
        let state = PhotoViewerTransitionState()
        let photoID = UUID()
        state.begin(source(photoID: photoID))
        state.publishDestination(
            CGRect(x: 0, y: 0, width: 10, height: 10),
            image: NSImage(size: CGSize(width: 5, height: 5)),
            photoID: UUID()
        )
        #expect(state.destinationImage == nil)
        #expect(state.destinationGlobalRect == nil)
    }

    @Test func resetClearsTheViewerBitmap() {
        let state = PhotoViewerTransitionState()
        let photoID = UUID()
        state.begin(source(photoID: photoID))
        state.publishDestination(
            CGRect(x: 0, y: 0, width: 10, height: 10),
            image: NSImage(size: CGSize(width: 5, height: 5)),
            photoID: photoID
        )
        #expect(state.destinationImage != nil)

        state.reset()
        #expect(state.destinationImage == nil)
        #expect(state.displayedImage == nil)
    }
}

@MainActor
@Test func screenRectReportsLatestAttachedLayoutAfterUpdate() async {
    func drainMainQueue() async {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async { continuation.resume() }
        }
    }

    let window = NSWindow(contentRect: CGRect(x: 20, y: 30, width: 300, height: 200),
                          styleMask: .borderless, backing: .buffered, defer: false)
    let view = ScreenRectReader.ReportingView(frame: .zero)
    var frames: [CGRect] = []
    view.onChange = { frames.append($0) }
    window.contentView?.addSubview(view)
    view.report()
    view.frame = CGRect(x: 10, y: 15, width: 50, height: 60)
    view.report()
    #expect(frames.isEmpty)
    await drainMainQueue()
    #expect(frames == [window.convertToScreen(view.frame)])
    view.report()
    await drainMainQueue()
    #expect(frames.count == 1)
    view.frame.origin.x += 2
    view.report()
    view.removeFromSuperview()
    await drainMainQueue()
    #expect(frames.count == 1)
}

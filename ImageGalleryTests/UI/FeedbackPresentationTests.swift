import Foundation
import Testing
@testable import ImageGallery

@MainActor
struct FeedbackPresentationTests {
    private func banner(_ fraction: Double?, filename: String?, cancelling: Bool = false) -> ProgressBannerContent {
        ProgressBannerContent(title: "Import", cancellingTitle: "Cancelling", cancelTitle: "Cancel",
                              currentFilename: filename, fraction: fraction, isCancelling: cancelling,
                              accessibilityIdentifier: "banner", cancelAccessibilityIdentifier: "cancel")
    }

    @Test func progressIncludesPercentageAndFilenameWithoutInventingAnEstimate() {
        let percent = 0.62.formatted(.percent.precision(.fractionLength(0)))
        #expect(banner(0.62, filename: "lake.dng").accessibilityValue == percent + " · lake.dng")
        #expect(banner(0.62, filename: "").accessibilityValue == percent)
        #expect(banner(nil, filename: "lake.dng").accessibilityValue == "lake.dng")
        #expect(banner(nil, filename: nil).accessibilityValue.isEmpty)
        #expect(banner(nil, filename: nil, cancelling: true).displayTitle == "Cancelling")
    }

    @Test func progressClampsEndpointsAndRejectsInvalidEstimates() {
        #expect(MaterialProgressTrack.normalized(-0.01) == 0)
        #expect(MaterialProgressTrack.normalized(1.02) == 1)
        #expect(MaterialProgressTrack.normalized(0.62) == 0.62)
        #expect(MaterialProgressTrack.normalized(.nan) == nil)
        #expect(banner(.infinity, filename: "lake.dng").accessibilityValue == "lake.dng")
    }

    @Test func overlayRenderingPrioritizesContrastAndNeverBlursWhenReduced() {
        #expect(OverlayRendering.resolve(reduceTransparency: false, increaseContrast: false) == .material)
        #expect(OverlayRendering.resolve(reduceTransparency: true, increaseContrast: false) == .opaque)
        for reduced in [true, false] {
            #expect(OverlayRendering.resolve(reduceTransparency: reduced, increaseContrast: true) == .highContrast)
        }
        #expect(OverlayRendering.material.lineWidth < OverlayRendering.opaque.lineWidth)
        #expect(OverlayRendering.opaque.lineWidth < OverlayRendering.highContrast.lineWidth)
    }

    @Test func criticalSurfaceAndDismissalFollowSeverity() {
        #expect(ToastView.ToastType.error.feedbackSurfaceTone == .critical)
        #expect(ToastView.ToastType.warning.feedbackSurfaceTone == .neutral)
        #expect(OperationFeedbackPolicy.requiresAcknowledgment(type: .error, hasUndoAction: false, hasFollowUpAction: false))
        #expect(OperationFeedbackPolicy.requiresAcknowledgment(type: .info, hasUndoAction: true, hasFollowUpAction: false))
        #expect(!OperationFeedbackPolicy.requiresAcknowledgment(type: .success, hasUndoAction: false, hasFollowUpAction: false))
    }

    @Test func importReasonOnlyOmitsTheSameTrailingFilename() {
        func displayed(_ reason: String?) -> String? {
            ImportReport.Entry(filename: "a.md", outcome: .failed, reason: reason).detailReason
        }
        #expect(displayed("Read failed: a.md") == "Read failed")
        #expect(displayed("Read failed：a.md") == "Read failed")
        #expect(displayed("Read failed: b.md") == "Read failed: b.md")
        #expect(displayed("Read failed: a.md (permission)") == "Read failed: a.md (permission)")
        #expect(displayed(nil) == nil)
    }

    @Test func deletionTitleIncludesSelectionCount() {
        #expect(Copy.alertDeleteNPhotos(1).contains("1"))
        #expect(Copy.alertDeleteNPhotos(23).contains("23"))
    }
}

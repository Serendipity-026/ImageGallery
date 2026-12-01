import CoreGraphics
import Testing
@testable import ImageGallery

struct DocumentPageMetricsTests {
    @Test func portraitFormatsUsePaperShape() {
        for ext in ["pdf", "doc", "docx", "md", "markdown", "txt", "unknown", "PDF"] {
            #expect(DocumentPageMetrics.paperAspect(forExtension: ext) == DocumentPageMetrics.portraitAspect)
        }
    }

    @Test func spreadsheetsAndSlidesUseTheirOwnShapes() {
        for ext in ["xls", "xlsx", "csv", "XLSX"] {
            #expect(DocumentPageMetrics.paperAspect(forExtension: ext) == DocumentPageMetrics.landscapeAspect)
        }
        for ext in ["ppt", "pptx"] {
            #expect(DocumentPageMetrics.paperAspect(forExtension: ext) == DocumentPageMetrics.widescreenAspect)
        }
    }

    @Test func fittedPaperKeepsAspectInsideCanvas() {
        let canvas = CGSize(width: 1200, height: 760)
        let portrait = DocumentPageMetrics.fittedPaperSize(
            in: canvas,
            aspect: DocumentPageMetrics.portraitAspect
        )
        #expect(portrait.height <= canvas.height)
        #expect(portrait.width <= canvas.width)
        #expect(abs(portrait.width / portrait.height - DocumentPageMetrics.portraitAspect) < 0.001)
        // A tall page is limited by the canvas height, so it does not fill the width.
        #expect(abs(portrait.height - canvas.height) < 0.5)

        let landscape = DocumentPageMetrics.fittedPaperSize(
            in: canvas,
            aspect: DocumentPageMetrics.landscapeAspect
        )
        #expect(landscape.height < canvas.height)
        #expect(abs(landscape.width / landscape.height - DocumentPageMetrics.landscapeAspect) < 0.001)
    }

    @Test func fittedPaperNeverExceedsMaximumWidth() {
        let wideCanvas = CGSize(width: 4000, height: 900)
        let size = DocumentPageMetrics.fittedPaperSize(
            in: wideCanvas,
            aspect: DocumentPageMetrics.widescreenAspect
        )
        #expect(size.width == DocumentPageMetrics.maximumPaperWidth)
        #expect(size.height < wideCanvas.height)
    }

    @Test func fittedPaperSurvivesDegenerateGeometry() {
        let nan = CGFloat.nan
        for available in [CGSize.zero, CGSize(width: -10, height: 100), CGSize(width: 100, height: nan)] {
            let size = DocumentPageMetrics.fittedPaperSize(in: available, aspect: nan)
            #expect(size.width > 0)
            #expect(size.height > 0)
            #expect(size.width.isFinite)
            #expect(size.height.isFinite)
        }
    }
}

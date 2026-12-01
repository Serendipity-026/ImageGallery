//
//  DocumentPageMetrics.swift
//  ImageGallery
//
//  Paper geometry for the document half of the immersive viewer.
//
//  Documents are shown the way Preview shows a page: a paper card floating on
//  the viewer canvas instead of a file painted edge to edge. The page aspect
//  comes from the format (PDF pages are measured, office formats use their
//  default page shape) and the card is fitted into the canvas with breathing
//  room, so a document never covers the whole window.
//

import CoreGraphics

nonisolated enum DocumentPageMetrics {
    /// A4/Letter portrait: height / width.
    static let portraitAspect: CGFloat = 1.0 / 1.414
    /// A4/Letter landscape: width / height.
    static let landscapeAspect: CGFloat = 1.414
    /// 16:9 presentation slide: width / height.
    static let widescreenAspect: CGFloat = 16.0 / 9.0

    /// Widest paper the canvas ever draws, independent of window size.
    static let maximumPaperWidth: CGFloat = 840

    /// Page shape used before a format is measured. PDF overrides this with the
    /// real first-page bounds; office formats use the page shape the format's
    /// default template produces.
    static func paperAspect(forExtension fileExtension: String) -> CGFloat {
        switch fileExtension.lowercased() {
        case "xls", "xlsx", "csv":
            return landscapeAspect
        case "ppt", "pptx":
            return widescreenAspect
        case "pdf", "doc", "docx", "md", "markdown", "txt", "rtf":
            return portraitAspect
        default:
            return portraitAspect
        }
    }

    /// Fits a page of the given aspect (width / height) into the canvas.
    ///
    /// The result always keeps the page aspect, never exceeds the available
    /// canvas or the maximum width, and never returns a non-positive size for
    /// degenerate geometry (the viewer can report zero while a split view
    /// settles).
    static func fittedPaperSize(
        in available: CGSize,
        aspect: CGFloat,
        maximumWidth: CGFloat = maximumPaperWidth
    ) -> CGSize {
        guard available.width.isFinite,
              available.height.isFinite,
              available.width > 0,
              available.height > 0,
              aspect.isFinite,
              aspect > 0
        else {
            return CGSize(width: maximumWidth, height: maximumWidth / portraitAspect)
        }

        let widthLimit = min(available.width, maximumWidth)
        let width = min(widthLimit, available.height * aspect)
        return CGSize(width: width, height: width / aspect)
    }
}

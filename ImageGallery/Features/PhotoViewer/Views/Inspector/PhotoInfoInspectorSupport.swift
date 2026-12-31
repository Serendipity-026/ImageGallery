//
//  PhotoInfoInspectorSupport.swift
//  ImageGallery
//
//  Right-side grouped inspector panel for the large-photo viewer.
//
//  视觉规范 (macOS Photos 真版):
//   - Viewer-owned trailing inspector stays inside the main window
//   - section header: secondary, semibold caption
//   - key-value row: label (caption) + value (body, monospacedDigit)
//   - 显隐: Viewer-owned floating-presentation state
//   - I 键 toggle
//
//  分组字段:
//   - 可编辑信息: note
//   - 基础信息: filename / capture date / dimensions / fileSize
//   - 文件位置: fileURL.path / parent folder name (如果有)
//   - 整理: tags / albums / rating are directly actionable
//

import SwiftUI

nonisolated enum MediaFileTypePresentation {
    static func name(for url: URL) -> String {
        if LibraryMediaKind.candidate(for: url) == .webLink { return LibraryMediaKind.webLink.sidebarTitle }
        guard !url.pathExtension.isEmpty else {
            return String(localized: "tableFileTypeUnknown", defaultValue: "未知文件类型")
        }
        return url.pathExtension.uppercased()
    }
}

/// Use the project ancestry in inspector menus so identically named children
/// remain distinguishable without changing their membership identifiers.
struct InspectorProjectPaths {
    private let foldersByID: [UUID: Folder]

    init(folders: [Folder]) {
        foldersByID = Dictionary(folders.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    func path(for folder: Folder) -> String {
        var names: [String] = []
        var visited: Set<UUID> = []
        var current: Folder? = folder
        while let project = current, visited.insert(project.id).inserted {
            names.append(project.name)
            current = project.parentID.flatMap { foldersByID[$0] }
        }
        return names.reversed().joined(separator: " / ")
    }
}

/// File location belongs to the image on disk. Album membership is displayed
/// separately in the organization section and must not be presented as a
/// physical folder.
nonisolated enum PhotoInfoInspectorLocation {
    static func aspectRatio(width: Int, height: Int) -> String {
        guard width > 0, height > 0 else { return "—" }
        var a = width
        var b = height
        while b != 0 { (a, b) = (b, a % b) }
        return "\(width / a):\(height / a)"
    }

    static func folderName(for fileURL: URL) -> String? {
        let folderName = fileURL.deletingLastPathComponent().lastPathComponent
        return folderName.isEmpty ? nil : folderName
    }
}

nonisolated enum PhotoInfoInspectorPresentation {
    static func pdfPageCount(currentURL: URL?, loadedURL: URL?, position: PDFPagePosition) -> Int? {
        guard let currentURL, currentURL.pathExtension.lowercased() == "pdf",
              currentURL == loadedURL, position.isKnown else { return nil }
        return position.pageCount
    }

    static func showsImageMeasurements(for url: URL) -> Bool {
        switch LibraryMediaKind.candidate(for: url) {
        case .document, .audio, .webLink: false
        default: true
        }
    }

    static func dateSourceDescription(_ source: PhotoCaptureDateSource?) -> String {
        switch source {
        case .exifOriginal:
            String(localized: "inspectorDateSourceExif", defaultValue: "来源：拍摄元数据")
        case .fileCreation:
            String(localized: "inspectorDateSourceFile", defaultValue: "来源：文件创建时间")
        case .importTime, .legacyImportTime, nil:
            String(localized: "inspectorDateSourceImport", defaultValue: "来源：导入时间")
        case .userEdited:
            String(localized: "inspectorDateSourceEdited", defaultValue: "来源：手动设置")
        }
    }
}

nonisolated enum PhotoInfoInspectorMetrics {
    static let minimumWidth: CGFloat = 300
    static let idealWidth: CGFloat = 320
    static let maximumWidth: CGFloat = 440
    /// The wide viewer's floating inspector includes its 12pt insets on both
    /// sides. Keeping its occupied width explicit lets the responsive policy
    /// preserve the canvas minimum instead of treating the visual margin as
    /// free space.
    static let floatingDrawerWidth: CGFloat = idealWidth + 24
    static let panelMinimumHeight: CGFloat = 480
    static let panelIdealHeight: CGFloat = 620
    static let labelWidth = PhotosChromeRhythm.inspectorLabelWidth
    static let rowSpacing: CGFloat = PhotosChromeRhythm.inspectorRowSpacing
    static let sectionSpacing: CGFloat = PhotosChromeRhythm.inspectorSectionSpacing
}

/// Edge-attached inspector column shared by the viewer metadata drawer and
/// the library batch inspector.
extension View {
    func inspectorDrawerChrome() -> some View {
        self
            .frame(
                minWidth: PhotoInfoInspectorMetrics.minimumWidth,
                idealWidth: PhotoInfoInspectorMetrics.idealWidth,
                maxWidth: PhotoInfoInspectorMetrics.maximumWidth,
                maxHeight: .infinity
            )
            .background(Surface.WorkspaceLayer.inspector)
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(Surface.WorkspaceLayer.boundary)
                    .frame(width: 1)
                    .accessibilityHidden(true)
            }
            .frame(width: PhotoInfoInspectorMetrics.idealWidth)
            .frame(maxHeight: .infinity)
    }
}

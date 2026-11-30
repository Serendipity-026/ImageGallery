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
    static let labelWidth: CGFloat = 72
    static let rowSpacing: CGFloat = PhotosChromeRhythm.inspectorRowSpacing
    static let sectionSpacing: CGFloat = PhotosChromeRhythm.inspectorSectionSpacing
}

/// Semantic type hierarchy for the narrow inspector: section context stays
/// quiet, field labels recede, and values remain comfortably readable.
enum PhotoInfoInspectorTypography {
    static let headerTitle = Typography.headline
    static let sectionTitle = Typography.subheadline.weight(.semibold)
    static let fieldLabel = Typography.caption
    static let fieldValue = Typography.body.monospacedDigit()
}

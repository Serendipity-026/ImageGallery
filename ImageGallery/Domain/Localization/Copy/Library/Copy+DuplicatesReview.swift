import Foundation

extension Copy.Library {
    static let duplicateReviewTitle = String(localized: "duplicateReviewTitle", defaultValue: "重复照片")
    /// Short toolbar label that survives AppKit item compression.
    static let duplicateReviewShortLabel = String(
        localized: "duplicateReviewShortLabel",
        defaultValue: "重复组"
    )
    static func duplicateReviewSubtitle(_ groups: Int, photos: Int) -> String {
        String.localizedStringWithFormat(
            String(localized: "duplicateReviewSubtitle", defaultValue: "%lld 组 · %lld 张照片"),
            groups,
            photos
        )
    }
    static let duplicateReviewEmptyDetail = String(
        localized: "duplicateReviewEmptyDetail",
        defaultValue: "图库中没有具有相同文件内容的照片。"
    )
    static let duplicateCleanupAction = String(localized: "duplicateCleanupAction", defaultValue: "检查并清理…")
    static let duplicateCleanupConfirmTitle = String(
        localized: "duplicateCleanupConfirmTitle",
        defaultValue: "合并信息并清理重复照片？"
    )
    static func duplicateCleanupConfirmMessage(_ count: Int) -> String {
        String.localizedStringWithFormat(
            String(
                localized: "duplicateCleanupConfirmMessage",
                defaultValue: "将所选保留项合并评分、备注、标签、项目和拍摄信息，其余 %lld 项素材移到最近删除。"
            ),
            count
        )
    }
    static let duplicateCleanupConfirmAction = String(
        localized: "duplicateCleanupConfirmAction",
        defaultValue: "合并并移到最近删除"
    )
    static func duplicateCleanupComplete(_ count: Int, merged: Int) -> String {
        String.localizedStringWithFormat(
            String(
                localized: "duplicateCleanupComplete",
                defaultValue: "已将 %lld 张重复照片移到最近删除，并合并 %lld 项信息"
            ),
            count,
            merged
        )
    }
    static func duplicateGroupTitle(_ index: Int) -> String {
        String.localizedStringWithFormat(
            String(localized: "duplicateGroupTitle", defaultValue: "重复组 %lld"),
            index
        )
    }
    static func duplicateGroupPhotoCount(_ count: Int) -> String {
        String.localizedStringWithFormat(
            String(localized: "duplicateGroupPhotoCount", defaultValue: "%lld 张相同照片"),
            count
        )
    }
    static let duplicateRecommendedBadge = String(localized: "duplicateRecommendedBadge", defaultValue: "推荐")
    static let duplicateKeepThisCopy = String(localized: "duplicateKeepThisCopy", defaultValue: "保留此项")
    static let duplicateChooseAsKeeper = String(localized: "duplicateChooseAsKeeper", defaultValue: "选择保留")

    static func duplicateRecommendationSummary(_ reasons: [DuplicateKeepReason]) -> String {
        reasons.map {
            switch $0 {
            case .availableOriginal:
                String(localized: "duplicateReasonAvailable", defaultValue: "原始文件可用")
            case .higherRating:
                String(localized: "duplicateReasonRating", defaultValue: "评分较高")
            case .richerMetadata:
                String(localized: "duplicateReasonMetadata", defaultValue: "信息更完整")
            case .newerImport:
                String(localized: "duplicateReasonNewer", defaultValue: "最近导入")
            }
        }.joined(separator: " · ")
    }
}

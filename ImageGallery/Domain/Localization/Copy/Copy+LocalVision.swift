import Foundation

extension Copy.LocalVision {
    static let visionTitle = String(localized: "visionTitle", defaultValue: "本机视觉分析")
    static let visionScore = String(localized: "visionScore", defaultValue: "审美参考")
    static let visionEdge = String(localized: "visionEdge", defaultValue: "边缘对比")
    static let visionHighlights = String(localized: "visionHighlights", defaultValue: "近白像素")
    static let visionShadows = String(localized: "visionShadows", defaultValue: "近黑像素")
    static let visionHint = String(localized: "visionHint", defaultValue: "基于预览图。边缘对比也受纹理影响，亮暗占比不代表曝光错误。")
    static let visionSmall = String(localized: "visionSmall", defaultValue: "预览尺寸较小，数值不宜与大图直接比较。")
    static let visionPrivacy = String(localized: "visionPrivacy", defaultValue: "仅分析当前照片，不上传，不改变评分。")
    static let visionRunning = String(localized: "visionRunning", defaultValue: "正在本机分析…")
    static let visionFailed = String(localized: "visionFailed", defaultValue: "分析失败，请确认文件可读后重试。")
    static let visionStart = String(localized: "visionStart", defaultValue: "分析照片")
    static let visionClear = String(localized: "visionClear", defaultValue: "清除分析缓存")
}

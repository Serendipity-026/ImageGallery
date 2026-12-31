import Foundation

extension Copy.AI {
    static let aiTitle = String(localized: "aiTitle", defaultValue: "AI 与智能分析")
    static let aiPrivacy = String(localized: "aiPrivacy", defaultValue: "仅在本机检测，不读取图库，不上传照片。")
    static let aiLocal = String(localized: "aiLocal", defaultValue: "本机分析")
    static let aiVision = String(localized: "aiVision", defaultValue: "用内置测试图检查相似度分析和审美评分，无需订阅。")
    static let aiExternal = String(localized: "aiExternal", defaultValue: "可选外部应用")
    static let aiScope = String(localized: "aiScope", defaultValue: "仅检查安装情况，不启动应用。授权、图片支持和处理位置均未验证。")
    static let aiReady = String(localized: "aiReady", defaultValue: "本机可用")
    static let aiDetected = String(localized: "aiDetected", defaultValue: "已检测到 · 未连接")
    static let aiMissing = String(localized: "aiMissing", defaultValue: "未检测到")
    static let aiDenied = String(localized: "aiDenied", defaultValue: "访问被拒绝")
    static let aiTimeout = String(localized: "aiTimeout", defaultValue: "检测超时")
    static let aiUnavailable = String(localized: "aiUnavailable", defaultValue: "暂不可用")
    static let aiChecking = String(localized: "aiChecking", defaultValue: "正在检测…")
    static let aiRefresh = String(localized: "aiRefresh", defaultValue: "重新检测")
    static let aiDetection = String(localized: "aiDetection", defaultValue: "能力检测")
    static let aiFallback = String(localized: "aiFallback", defaultValue: "本机检测未通过。仍可手动选片，不会切换到外部服务。")
}

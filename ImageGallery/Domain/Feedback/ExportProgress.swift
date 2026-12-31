/// 批量导出进行中的进度，驱动主窗口的导出进度 banner。
/// 结构与 `ImportProgress` 对齐，但只保留导出需要的成功 / 失败计数。
struct ExportProgress: Equatable, Sendable {
    var current: Int = 0
    var total: Int = 0
    var successCount: Int = 0
    var failureCount: Int = 0
    /// The user asked to stop. Keep the progress surface visible until the
    /// active task has stopped scheduling new copies.
    var isCancelling: Bool = false
    var currentFilename: String? = nil

    var fraction: Double {
        total > 0 ? Double(current) / Double(total) : 0
    }
}

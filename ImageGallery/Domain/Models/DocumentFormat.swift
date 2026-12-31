import Foundation

nonisolated enum DocumentFormat: String, CaseIterable, Codable, Sendable {
    case pdf, word, excel, powerpoint, markdown

    func matches(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        switch self {
        case .pdf: return ext == "pdf"
        case .word: return ["doc", "docx"].contains(ext)
        case .excel: return ["xls", "xlsx"].contains(ext)
        case .powerpoint: return ["ppt", "pptx"].contains(ext)
        case .markdown: return ["md", "markdown"].contains(ext)
        }
    }
}

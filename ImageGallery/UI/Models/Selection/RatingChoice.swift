import Foundation

/// A nil rating is a mixed selection. Clicking a star always resolves it.
nonisolated struct RatingChoice {
    let current: Int?
    let star: Int

    var filled: Bool { star <= (current ?? 0) }
    var clears: Bool { current == star }
    var next: Int { clears ? 0 : star }
    var symbol: String { filled ? "star.fill" : "circle.fill" }
}

/// Only the action is shared. Each cell still draws its own rating.
struct BatchRatingScope: Equatable {
    let count: Int
    let rating: Int?

    @MainActor
    static func commonRating(_ selected: [Photo]) -> Int? {
        guard let first = selected.first?.rating else { return nil }
        return selected.dropFirst().allSatisfy { $0.rating == first } ? first : nil
    }

    var selectionLabel: String {
        String.localizedStringWithFormat(String(localized: "inspectorSelectedMaterials", defaultValue: "已选 %lld 项素材"), count)
    }

    func label(for star: Int) -> String {
        if rating == star {
            return String.localizedStringWithFormat(String(localized: "clearSelectionRating", defaultValue: "清除 %lld 项素材的评分"), count)
        }
        return String.localizedStringWithFormat(String(localized: "setSelectionRating", defaultValue: "将 %lld 项素材设为 %lld 星"), count, star)
    }
}

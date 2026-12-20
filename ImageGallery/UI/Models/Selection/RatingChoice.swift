/// A nil rating is a mixed selection. Clicking a star always resolves it.
nonisolated struct RatingChoice {
    let current: Int?
    let star: Int

    var filled: Bool { star <= (current ?? 0) }
    var clears: Bool { current == star }
    var next: Int { clears ? 0 : star }
    var symbol: String { filled ? "star.fill" : "circle.fill" }
}

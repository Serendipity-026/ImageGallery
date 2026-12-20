import Testing
@testable import ImageGallery

struct RatingChoiceTests {
    @Test func onlyTheCurrentStarClearsAndMixedValuesResolveDirectly() {
        for star in 1...5 {
            #expect(RatingChoice(current: nil, star: star).next == star)
            for rating in 0...5 {
                let choice = RatingChoice(current: rating, star: star)
                #expect(choice.filled == (star <= rating))
                #expect(choice.next == (star == rating ? 0 : star))
                #expect(choice.symbol == (star <= rating ? "star.fill" : "circle.fill"))
            }
        }
    }
}

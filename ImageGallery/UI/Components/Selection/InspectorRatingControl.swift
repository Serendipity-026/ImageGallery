import SwiftUI

/// A nil value represents a mixed selection; clicking any position applies it
/// to the whole selection. A shared current rating toggles off when clicked.
struct InspectorRatingControl: View {
    let rating: Int?
    let identifier: String
    let onSet: (Int) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(1...5, id: \.self) { star in
                let choice = RatingChoice(current: rating, star: star)
                Button {
                    onSet(choice.next)
                } label: {
                    Image(systemName: choice.symbol)
                        .font(choice.filled ? Typography.tableRatingFilledIcon : Typography.tableRatingEmptyIcon)
                        .foregroundStyle(choice.filled ? Surface.textPrimary : Surface.textSecondary)
                        .frame(width: LayoutMetrics.compactControlHeight, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(InspectorButtonStyle(shape: RoundedRectangle(cornerRadius: Radius.xs)))
                .accessibilityAddTraits(choice.clears ? .isSelected : [])
                .help(choice.clears ? String(localized: "photoRatingClearHint", defaultValue: "清除评级") : Copy.ratingStars(star))
                .accessibilityLabel(choice.clears ? String(localized: "photoRatingClearHint", defaultValue: "清除评级") : Copy.ratingStars(star))
                .accessibilityIdentifier("\(identifier)-\(star)")
            }
            if rating == nil {
                Text(Copy.batchInfoMixedValue)
                    .font(Typography.panelFieldLabel)
                    .foregroundStyle(Surface.textSecondary)
                    .padding(.leading, Spacing.xs)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.inspectorLabelRating)
        .accessibilityValue(rating.map { $0 == 0 ? Copy.detailNoRating : Copy.ratingStars($0) } ?? Copy.batchInfoMixedValue)
        .accessibilityIdentifier(identifier)
        .transaction { $0.animation = nil }
    }
}

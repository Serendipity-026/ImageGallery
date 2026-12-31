import SwiftUI

/// A nil value represents a mixed selection; clicking any position applies it
/// to the whole selection. A shared current rating toggles off when clicked.
struct InspectorRatingControl: View {
    let rating: Int?
    let identifier: String
    var bundle = Bundle.main
    let onSet: (Int) -> Void

    private var mixedTitle: String {
        bundle.localizedString(forKey: "batchInfoMixedValue", value: Copy.Library.batchInfoMixedValue, table: nil)
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(1...5, id: \.self) { star in
                let choice = RatingChoice(current: rating, star: star)
                let title = choice.clears
                    ? String(localized: "photoRatingClearHint", defaultValue: "清除评分", bundle: bundle)
                    : Copy.Navigation.ratingStars(star, bundle: bundle)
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
                .help(title)
                .accessibilityLabel(title)
                .accessibilityIdentifier("\(identifier)-\(star)")
            }
            if rating == nil {
                Text(mixedTitle)
                    .font(Typography.panelFieldLabel)
                    .foregroundStyle(Surface.textSecondary)
                    .padding(.leading, Spacing.xs)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(bundle.localizedString(forKey: "inspectorLabelRating", value: Copy.Panel.inspectorLabelRating, table: nil))
        .accessibilityValue(rating.map {
            $0 == 0 ? bundle.localizedString(forKey: "detailNoRating", value: Copy.Feedback.detailNoRating, table: nil)
                : Copy.Navigation.ratingStars($0, bundle: bundle)
        } ?? mixedTitle)
        .accessibilityIdentifier(identifier)
        .transaction { $0.animation = nil }
    }
}

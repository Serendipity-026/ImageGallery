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
                let filled = star <= (rating ?? 0)
                let clears = rating == star
                Button {
                    onSet(clears ? 0 : star)
                } label: {
                    Image(systemName: filled ? "star.fill" : "circle.fill")
                        .font(filled ? Typography.tableRatingFilledIcon : Typography.tableRatingEmptyIcon)
                        .foregroundStyle(filled ? Surface.textPrimary : Surface.textSecondary)
                        .frame(width: 22, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(InspectorButtonStyle(shape: RoundedRectangle(cornerRadius: Radius.xs)))
                .help(clears ? String(localized: "photoRatingClearHint", defaultValue: "清除评级") : Copy.ratingStars(star))
                .accessibilityLabel(clears ? String(localized: "photoRatingClearHint", defaultValue: "清除评级") : Copy.ratingStars(star))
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

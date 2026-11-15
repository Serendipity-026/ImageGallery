//
//  FeedbackSurface.swift
//  ImageGallery
//
//  Shared visual treatment for transient operation feedback. Keeping this
//  separate from each banner prevents small differences in radius, borders,
//  and elevation from accumulating across the library.
//

import SwiftUI

enum FeedbackSurfaceTone {
    case neutral
    case critical

    var tint: Color? {
        switch self {
        case .neutral: return nil
        case .critical: return .red
        }
    }
}

enum FeedbackPresentationMetrics {
    /// One readable measure for every transient result, regardless of whether
    /// it contains a short toast or an import summary with actions.
    static let maximumWidth: CGFloat = 520
}

struct FeedbackSurface: ViewModifier {
    let tone: FeedbackSurfaceTone
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var usesIncreasedContrast: Bool { increaseContrastOverride }
    private var borderOpacity: Double {
        switch tone {
        case .neutral: usesIncreasedContrast ? 0.9 : 0.6
        case .critical: usesIncreasedContrast ? 0.65 : 0.35
        }
    }
    private var borderWidth: CGFloat {
        usesIncreasedContrast ? BorderWidth.standard : BorderWidth.hairline
    }

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: Radius.popover, style: .continuous)
                    // Transient feedback sits above photos and can otherwise
                    // inherit a visually busy backdrop. Honor macOS's Reduce
                    // Transparency preference with the system window surface
                    // while retaining native material in the default mode.
                    .fill(
                        reduceTransparency
                            ? AnyShapeStyle(Color(nsColor: .windowBackgroundColor))
                            : AnyShapeStyle(.regularMaterial)
                    )
            }
            .background {
                if let tint = tone.tint {
                    RoundedRectangle(cornerRadius: Radius.popover, style: .continuous)
                        .fill(tint.opacity(0.08))
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: Radius.popover, style: .continuous)
                    .strokeBorder(
                        (tone.tint ?? Color(nsColor: .separatorColor)).opacity(borderOpacity),
                        lineWidth: borderWidth
                    )
            }
            .shadow(
                color: Elevation.toast(for: colorScheme).color,
                radius: Elevation.toast(for: colorScheme).radius,
                y: Elevation.toast(for: colorScheme).y
            )
    }
}

extension View {
    /// Use the same material, edge treatment, and elevation for feedback that
    /// floats above library content: results, progress, and safe next steps.
    func feedbackSurface(tone: FeedbackSurfaceTone = .neutral) -> some View {
        modifier(FeedbackSurface(tone: tone))
    }
}

import CoreGraphics

/// Central visual contract for the custom AppKit photo grid. Keeping these
/// states independent prevents selection, keyboard focus and file availability
/// from collapsing into one blue border.
nonisolated struct NativePhotoCellVisualState: Equatable, Sendable {
    enum FocusTreatment: Equatable, Sendable {
        case none
        case systemOuterRing
        case selectedInnerContrastRing
    }

    let isSelected: Bool
    let isHovered: Bool
    let isKeyboardFocused: Bool
    let isUnavailable: Bool
    let prefersIncreasedContrast: Bool

    init(
        isSelected: Bool,
        isHovered: Bool = false,
        isKeyboardFocused: Bool,
        isUnavailable: Bool,
        prefersIncreasedContrast: Bool = false
    ) {
        self.isSelected = isSelected
        self.isHovered = isHovered
        self.isKeyboardFocused = isKeyboardFocused
        self.isUnavailable = isUnavailable
        self.prefersIncreasedContrast = prefersIncreasedContrast
    }

    var selectionBorderWidth: CGFloat { isSelected ? (prefersIncreasedContrast ? 3 : 2) : 0 }
    /// Hover is deliberately quieter than selection and never replaces the
    /// system focus ring. It gives pointer users the same lightweight target
    /// confirmation as the Viewer filmstrip.
    var hoverBorderWidth: CGFloat { !isSelected && isHovered ? 1 : 0 }
    var thumbnailBorderWidth: CGFloat { selectionBorderWidth > 0 ? selectionBorderWidth : hoverBorderWidth }
    var focusTreatment: FocusTreatment {
        guard isKeyboardFocused else { return .none }
        return isSelected ? .selectedInnerContrastRing : .systemOuterRing
    }
    var imageAlpha: CGFloat { isUnavailable ? 0.58 : 1 }
    var showsUnavailableBadge: Bool { isUnavailable }
    var focusBorderWidth: CGFloat {
        switch focusTreatment {
        case .none: 0
        case .systemOuterRing: prefersIncreasedContrast ? 4 : 3
        case .selectedInnerContrastRing: prefersIncreasedContrast ? 2 : 1
        }
    }
}

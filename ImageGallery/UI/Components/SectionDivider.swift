import SwiftUI

extension View {
    /// Draw the rule inside the gap, without adding a second stack interval.
    /// The parent stack already supplies `stackSpacing` above this section.
    func sectionDivider(visible: Bool, stackSpacing: CGFloat, gap: CGFloat) -> some View {
        overlay(alignment: .top) {
            if visible {
                Rectangle()
                    .fill(Surface.WorkspaceLayer.rule)
                    .frame(height: 1)
                    .offset(y: -gap / 2)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .padding(.top, visible ? gap - stackSpacing : 0)
    }
}

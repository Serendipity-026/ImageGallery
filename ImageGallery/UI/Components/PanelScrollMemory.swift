import SwiftUI

/// Owned by the enclosing window or viewer session, never persisted to settings.
/// Geometry updates do not invalidate the entire workspace on every scroll tick.
@MainActor
final class PanelScrollMemory {
    struct Location: Equatable {
        let offset: CGFloat
        let atBottom: Bool

        init(offset: CGFloat = 0, maximum: CGFloat = 0) {
            self.offset = min(max(0, maximum), max(0, offset))
            atBottom = maximum > 1 && self.offset >= maximum - 1
        }
    }

    var location = Location()
}

struct RememberPanelScroll: ViewModifier {
    let memory: PanelScrollMemory
    @State private var position: ScrollPosition
    @State private var initialLocation: PanelScrollMemory.Location

    init(_ memory: PanelScrollMemory) {
        self.memory = memory
        let location = memory.location
        _initialLocation = State(initialValue: location)
        // The fixed header can take a second layout pass to reach its final
        // height. A point alone can be clamped against the temporary viewport.
        _position = State(initialValue: ScrollPosition(y: location.offset))
    }

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .task {
                guard initialLocation.atBottom else { return }
                await Task.yield()
                guard !Task.isCancelled else { return }
                position.scrollTo(edge: .bottom)
            }
            .onChange(of: ObjectIdentifier(memory)) { _, _ in
                position.scrollTo(edge: .top)
            }
            .onScrollGeometryChange(for: PanelScrollMemory.Location.self) { geometry in
                let insets = geometry.contentInsets
                return PanelScrollMemory.Location(
                    offset: geometry.contentOffset.y + insets.top,
                    maximum: geometry.contentSize.height + insets.top + insets.bottom - geometry.containerSize.height
                )
            } action: { _, location in
                memory.location = location
            }
    }
}

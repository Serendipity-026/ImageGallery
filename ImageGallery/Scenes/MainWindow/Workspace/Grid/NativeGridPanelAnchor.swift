import CoreGraphics

/// A narrower grid can be too short to show the original row at the top.
/// Remember the unclamped row while the user remains at the constrained origin.
nonisolated struct NativeGridPanelAnchor {
    private let row: CGFloat
    let columns: Int
    var lastOrigin: CGFloat

    init?(y: CGFloat, inset: CGFloat, stride: CGFloat, columns: Int) {
        guard y > inset, stride > 0, columns > 0 else { return nil }
        row = (y - inset) / stride
        self.columns = columns
        lastOrigin = y
    }

    func origin(stride: CGFloat, inset: CGFloat) -> CGFloat {
        row * stride + inset
    }

    func matches(y: CGFloat, columns: Int) -> Bool {
        self.columns == columns && abs(lastOrigin - y) <= 1
    }
}

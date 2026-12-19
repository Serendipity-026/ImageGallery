import SwiftUI
import Testing
@testable import ImageGallery

@MainActor
struct ActionButtonLayoutTests {
    @Test func disabledAndBusyLabelsKeepTheirFootprint() {
        for emphasis in [FormActionEmphasis.commit, .primary, .secondary, .replacement] {
            for title in ["取消", "重新检查", "恢复全部为默认"] {
                func size(busy: Bool = false, disabled: Bool = false) -> CGSize {
                    let button = FormActionButton(
                        title,
                        emphasis: emphasis,
                        loadingDescription: busy ? "正在检查各项状态…" : nil
                    ) {}
                    .disabled(disabled)
                    return NSHostingView(rootView: button).fittingSize
                }
                let idle = size()
                #expect(idle.height >= 28)
                #expect(idle.width >= 48)
                #expect(size(disabled: true) == idle)
                #expect(size(busy: true) == idle)
            }
        }
    }
}

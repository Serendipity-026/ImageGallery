//
//  OptionListPopoverController.swift
//  ImageGallery
//
//  V6.158 拆 3 file (主 file 收口, 70 行):
//    - OptionListPopoverController.swift (本 file, 70 行): 头 + 主 class (stored property + init) + import AppKit
//    - OptionListPopoverController+ItemView.swift (V6.158.1, 40 行): private final class OptionItemView<T>
//      - 内部 generic NSView subclass 存 item (NSView.tag 是 readonly)
//      - V5.80 selectionBackgroundLayer 引用 + layout override
//      - V5.97 iconView/labelView/checkmarkView 引用
//    - OptionListPopoverController+Testing.swift (V6.158.2, 40 行): extension V5.97 测试 hook
//      - struct RowState + rowState(at:) + allRowStates()
//      - 锁住 invariant: 切换 currentItem 后 4 个视觉立即同步
//    - OptionListPopoverController+Lifecycle.swift (V6.158.3, 179 行): loadView + makeOptionItem + 视觉 helper
//      - loadView 35 行: 3 层 sandwich (container → NSVisualEffectView.popoverHost → VStack) 范式
//      - makeOptionItem 91 行最大: 单个选项 icon + label + ✓ + bg layer + click handler
//      - applySelectionVisuals 15 行: 共享视觉更新 (4 个视觉同步: bg/icon tint/label color/checkmark)
//      - refreshSelectionVisuals 21 行: currentItem 改变遍历所有 row 同步
//
//  V5.77 NEW: 通用 option list NSPopover 控制器
//    替代 V5.72 LayoutModePopoverController + V5.74 DensityPopoverController + V5.75 SortOptionPopoverController
//    3 个 ~140 行 popover 重复 99% → 1 个 generic + 3 个 conformance (V5.77 protocol 文件)
//
//  约束: T: OptionListItem (displayName + iconName) + CaseIterable (遍历) + Equatable (识别 current)
//  Visual: 3 层 sandwich (container → NSVisualEffectView.popoverHost → VStack) + ✓ + 28pt item (V6.95.20 24→28)
//  Layout: chevron/badges 永远占位 (V5.76) 防止选中/取消视觉位移
//
//  V6.158 拆 3 file (3 commit 拆法):
//    V6.158.1: 抽 private final class OptionItemView<T> → +ItemView.swift (主 file 262 → 236, -10%)
//    V6.158.2: 抽 extension V5.97 测试 hook → +Testing.swift (主 file 236 → 210, -11%)
//    V6.158.3: 抽 loadView + makeOptionItem + 视觉 helper → +Lifecycle.swift (主 file 210 → 70, -67%)
//
//  范式: 顶层类型/extension 整块抽到独立 file, 跟 V6.156 / V6.157 范式一致
//    0 业务逻辑改动, 0 调用方变化 (OptionListPopoverController<T>(currentItem:minWidth:) 直接 init OK)
//
import AppKit

/// V5.77: 通用 option list popover——3 行可用, 跟 layoutMode / density / sort popover 视觉一致
///   Photos 范式: 工具栏单按钮单 popover, 选中 accent color + ✓ 标记
final class OptionListPopoverController<T: OptionListItem>: NSViewController {  // access-scan: ignore nsobject_mainactor_missing AppKit NSViewController 子类, 项目 default-isolation=MainActor, 隐式 @MainActor 已生效 (V6.199.5)
    /// V5.77: 用户选项回调——caller 写入 UserSettings + 更新 toolbar icon
    var onSelect: ((T) -> Void)?

    /// V5.77: 当前选中的 item——画 ✓ + accent 前景
    /// V5.97: internal(set) + didSet → refreshSelectionVisuals()——保证 row 视觉跟 currentItem 同步
    ///   V5.96 stored property 赋值不触发 AppKit 重绘, row 视觉冻结到下次 loadView()
    ///   (用户报告: 工具栏立即更新, popover 下次开才显示新选中)
    ///   internal(set) 让测试可写——锁住"setter 触发视觉刷新" invariant
    internal(set) var currentItem: T {
        didSet {
            guard oldValue != currentItem else { return }
            refreshSelectionVisuals()
        }
    }

    /// V5.77: popover 最小宽度 (默认 140, sort 用 160 因 7 选项 label 较长)
    let minWidth: CGFloat  // V6.169.14: internal — +Lifecycle makeOptionItem 跨 file 访问

    let stackView: NSStackView  // V6.169.12: internal — 跨 +Lifecycle / +Testing 访问

    init(currentItem: T, minWidth: CGFloat = 140) {
        self.currentItem = currentItem
        self.minWidth = minWidth
        self.stackView = NSStackView()
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("not implemented") }

    /// V5.97: 点击 row 切换 currentItem + 0.15s 后 dismiss
    /// V6.169.12: 从 +Lifecycle 搬回主类体内——generic class extension 不能含 @objc 成员 (Swift 限制)
    @objc func handleItemClick(_ sender: NSClickGestureRecognizer) {
        guard let rowView = sender.view as? OptionItemView<T> else { return }
        let selectedItem = rowView.item
        // V5.97: setter 触发 didSet → refreshSelectionVisuals()——row 视觉立刻同步
        currentItem = selectedItem
        onSelect?(selectedItem)
        // V5.96: 0.15s 延迟 dismiss——让用户看到新选中状态再关闭 (Photos 范式)
        // V5.97: 视觉刷新现在是 0ms (didSet 同步触发), 0.15s 留作"确认感"——点完看一眼再收
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            self?.view.window?.contentViewController?.dismiss(nil)
        }
    }

    /// V5.77: 3 层 sandwich (container → NSVisualEffectView.popoverHost → VStack) 仿 V5.72 + nspopover-tamc-sandwich pattern
    /// V6.169.14: 从 +Lifecycle 搬回主类体内——generic class extension 不能含 override (Swift 限制)
    override func loadView() {
        let container = NSView()
        container.translatesAutoresizingMaskIntoConstraints = false

        let visualEffect = NSVisualEffectView.popoverHost()
        visualEffect.translatesAutoresizingMaskIntoConstraints = false

        stackView.orientation = .vertical
        stackView.alignment = .leading
        stackView.spacing = 2
        stackView.translatesAutoresizingMaskIntoConstraints = false

        for item in T.allCases {
            let row = makeOptionItem(for: item)
            stackView.addArrangedSubview(row)
        }

        visualEffect.addSubview(stackView)
        container.addSubview(visualEffect)

        NSLayoutConstraint.activate([
            visualEffect.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            visualEffect.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            visualEffect.topAnchor.constraint(equalTo: container.topAnchor),
            visualEffect.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            stackView.leadingAnchor.constraint(equalTo: visualEffect.leadingAnchor, constant: 12),
            stackView.trailingAnchor.constraint(equalTo: visualEffect.trailingAnchor, constant: -12),
            stackView.topAnchor.constraint(equalTo: visualEffect.topAnchor, constant: 4),
            stackView.bottomAnchor.constraint(equalTo: visualEffect.bottomAnchor, constant: -4)
        ])

        self.view = container
    }

}

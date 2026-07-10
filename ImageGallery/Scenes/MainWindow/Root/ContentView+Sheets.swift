//
//  ContentView+Sheets.swift
//  ImageGallery
//
//  Sheet modifiers used by the main window: batch rename, sharing, markup,
//  and smart-folder creation. AppKit stays imported here for
//  NSSharingServicePicker bridging.
//

import SwiftUI
import SwiftData
import AppKit

// MARK: - P4.2: 批量重命名 sheet
//
// Photos.app 范式: 弹 sheet, 模板实时 preview, Apply 调 ContentViewModel.batchRename
// File 菜单 ⌘⇧R 通过 NotificationCenter 触发 (绕过 menu 不能直接拿 SwiftUI state 的限制,
//   跟 V3.5.D .openSettingsRequested 同模式 — memory: V3.5.D 通知方案)
extension View {
    @MainActor
    func batchRenameSheet(
        model: ContentViewModel,
        selection: SelectionState,
        visiblePhotos: [Photo],
        showingBatchRename: Binding<Bool>
    ) -> some View {
        self
            .sheet(isPresented: showingBatchRename) {
                // 实时从 visiblePhotos 解析选中 (跟上一次 selection.selectedPhotos(in: visiblePhotos) 一致)
                let selectedPhotos = visiblePhotos.filter { selection.selectedIDs.contains($0.id) }
                BatchRenameSheet(
                    photos: selectedPhotos,
                    onApply: { template in
                        // 直接调 model.grid, 跟 batchMove 一样不通过 closure 包装
                        model.grid.batchRename(template: template)
                    }
                )
            }
    }
}

// MARK: - V6.19.0 (P0 #1): 分享 sheet (NSSharingServicePicker 多图)
//
// Photos.app 范式: File 菜单 ⌘⇧S → 弹 NSSharingServicePicker (AirDrop / Messages / Mail / Add to Photos)
// 单图分享走 cell context menu ShareLink (V6.19.0 加), 不进此 sheet
extension View {
    @MainActor
    func shareSheet(model: ContentViewModel) -> some View {
        self
            // V6.20.0 (code audit fix #7): binding setter 在 sheet dismiss 时清空 model.grid.sharingURLs
            //   之前 setter 是 _ in {} → URLs 永不清理 → 第二次 ⌘⇧E 选不同图仍弹老 URLs
            //   同时 fix: viewDidAppear 不再 fire 第二次 picker bug (sheet 重新 present 时 SwiftUI
            //   重新 make NSViewController, viewDidAppear 自然 fire — 之前 URLs 残留时 sheet 不重新 present)
            // V6.28: sharingURLs 在 model.grid
            .sheet(isPresented: bindable(
                model.grid.sharingURLs != nil,
                onDismiss: { model.grid.sharingURLs = nil }
            )) {
                if let urls = model.grid.sharingURLs, !urls.isEmpty {
                    SharePickerView(urls: urls)
                        .frame(minWidth: 400, minHeight: 300)
                }
            }
    }

    // V6.74 (SwiftUI .toolbar 真版): bindable 加 onDismiss 参数, sheet dismiss 时清状态
    //   之前签名 `_ isPresent: Bool` (V6.19.0), setter 是 _ in {} → 父 model 永不感知 dismiss
    //   现在 setter 收到 false → 调 onDismiss → 父清 sharingURLs / showingXxx
    //   跟 V6.20.0 code audit fix #7 (shareSheet dismiss 漏清 URLs) 同源, V6.74 顺路
    // V6.150: 从 ContentView+Lifecycle.swift 跟 shareSheet 一起搬过来 (V6.141 漏带)
    private func bindable(_ isPresent: Bool, onDismiss: @escaping () -> Void = {}) -> Binding<Bool> {
        Binding(
            get: { isPresent },
            set: { newValue in
                if !newValue { onDismiss() }
            }
        )
    }

    // V6.94.1: MarkupSheet — P0 #3 Markup feature
    //   弹 MarkupSheet (NSBezierPath 自绘 + 工具栏), Edit menu ⌘M 触发
    //   选中 1 张图时启用 (P0 #3 标注单图模式), 0/多张图弹 toast 提示
    //   跟 shareSheet 同模式 (extension View, .sheet + bindable)
    @MainActor
    func markupSheet(model: ContentViewModel, showingSheet: Binding<Bool>) -> some View {
        // V6.95.0: 第 2 参从 Bool 改 Binding<Bool> — 之前接 Bool 时在 .sheet(isPresented:) 内部
        //   用 bindable() 重新包, 等于闭包 setter 不能反向通知 model. 改成传 Binding 让 SwiftUI
        //   sheet 状态完全跟 Bindable(model.grid).showingMarkupSheet 双向同步, 避免 dismiss 边角案例
        // access-scan: ignore closure_self_capture SwiftUI View struct idiomatic — sheet 协议闭包要求 some View 返回, 隐式 self.model 捕获, View struct 短生命周期无 retain cycle 风险
        self.sheet(isPresented: showingSheet) {
            if let resolved = model.grid.resolvedSingle {
                // V6.138: 传 model 给 MarkupSheet — 标注保存失败时弹 toast
                MarkupSheet(photo: resolved.photo, model: model)
            } else {
                // 0 张或多张图选 — 弹空视图, dismiss 后回到 grid
                // (理论上 .onReceive 已 check 选中, 这里兜底)
                EmptyView()
            }
        }
    }
}

// V6.19.0 (P0 #1): NSSharingServicePicker SwiftUI wrapper
//   NSSharingServicePicker 是 AppKit-only, 用 NSViewControllerRepresentable 包
//   onAppear 自动调 picker.show() 弹系统 share UI
// V6.150: 从 ContentView+Lifecycle.swift 跟 shareSheet 一起搬过来 (V6.141 漏带)
struct SharePickerView: NSViewControllerRepresentable {
    let urls: [URL]

    func makeNSViewController(context: Context) -> NSViewController {
        let controller = SharePickerController(urls: urls)
        return controller
    }

    func updateNSViewController(_ nsViewController: NSViewController, context: Context) {}

    final class SharePickerController: NSViewController {
        let urls: [URL]

        init(urls: [URL]) {
            self.urls = urls
            super.init(nibName: nil, bundle: nil)
        }

        required init?(coder: NSCoder) { fatalError() }

        override func loadView() {
            view = NSView(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        }

        override func viewDidAppear() {
            super.viewDidAppear()
            // 弹 NSSharingServicePicker — AirDrop / Messages / Mail / Save / Add to Photos
            //   sheet 容器是 NSView, picker show relativeTo view
            let picker = NSSharingServicePicker(items: urls)
            // 0.1s 延迟让 sheet 动画完成再弹 picker (跟系统 Photos 行为一致)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                let view = self?.view ?? NSView()
                picker.show(relativeTo: NSRect(x: 200, y: 150, width: 1, height: 1), of: view, preferredEdge: .minY)
            }
        }
    }
}

// MARK: - P4.1.1: 智能文件夹创建 sheet
//
// Photos.app "Save as Smart Album" 范式
// 入口: 智能文件夹创建动作 → 设 model.showingNewSmartFolderSheet
// 此处 host sheet — ContentView 是 model @Bindable owner (跟 batchRenameSheet 同模式)
extension View {
    @MainActor
    func smartFolderCreateSheet(
        model: ContentViewModel,
        showingSheet: Binding<Bool>,
        pendingFilter: FilterState
    ) -> some View {
        self
            .sheet(isPresented: showingSheet) {
                SmartFolderCreateSheet(
                    initialFilter: pendingFilter,
                    onSave: { name, iconName, filterState in
                        // 直接调 model, 跟 createFolderFromAlert 范式一致
                        model.createSmartFolder(name: name, iconName: iconName, filterState: filterState)
                    }
                )
            }
    }
}

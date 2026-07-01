//
//  PhotoGridView+Tap.swift
//  ImageGallery
//
//  V6.128.1: 抽 handleTap + applyTapOutcome (V3.6.30/3.6.52 点击处理) 合 1 file
//    跟 V6.119-127 范式平行 — extension 跨 file 抽 private func 范式
//    0 业务改动, 2 个 private func 抽走 (合并 1 file 减少 file 数量)
//
//  关联字段:
//    - MultiSelectMath (Models/MultiSelectMath.swift, V3.6.30 抽的纯函数) — handleTap 调它算 outcome
//    - TapOutcome (Models/MultiSelectMath.swift) — applyTapOutcome 拆 outcome 写回 @State
//    - @State selection (主 file) — applyTapOutcome 改它
//

import Foundation
import SwiftUI
import AppKit

extension PhotoGridView {
    // ─── 处理点击 (V3.6.30: 抽成 MultiSelectMath.handleTap 纯函数 thin wrapper) ───
    private func handleTap(_ photo: Photo) {
        let modifiers = NSEvent.modifierFlags
        let modifier: ClickModifier = {
            if modifiers.contains(.command) { return .command }
            if modifiers.contains(.shift) { return .shift }
            return .plain
        }()
        // V3.6.52: 直接传当前 selection, 不再手工 destructure 3 个字段
        let photoIDs = photos.map { $0.id }
        let outcome = MultiSelectMath.handleTap(
            state: selection,
            photoID: photo.id,
            modifier: modifier,
            photoIDs: photoIDs
        )
        applyTapOutcome(outcome)
    }

    // ─── 应用 TapOutcome 到 @State (V3.6.52: 从 7 行收成 4 行) ───
    private func applyTapOutcome(_ outcome: TapOutcome) {
        switch outcome {
        case .singleSelect(let s), .toggleMultiSelect(let s), .rangeSelect(let s):
            selection = s
        }
    }
}

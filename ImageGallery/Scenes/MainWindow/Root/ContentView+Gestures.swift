//
//  ContentView+Gestures.swift
//  ImageGallery
//
//  ContentView gestures + 双击行为 (handlePhotoDoubleTap)
//  V6.96.43.1 (UI refactor): 从 ContentView.swift 抽出 — 1 抽 13 行 (1-indexed 194-206)
//
//  抽走段:
//   - V6.39.1 注释 (2 行, 双击行为背景)
//   - handlePhotoDoubleTap: 双击进入沉浸式查看
//
//  范式: 跟 V6.96.40 / V6.96.42 抽范式一致
//   - private func → func (跨 extension file internal, 跟 V6.96.33.2 navTick 范式一致)
//   - 0 业务逻辑改动 (双击行为 0 改)
//
//  双击统一进入沉浸式查看
//

import SwiftUI

extension ContentView {
    func handlePhotoDoubleTap(_ photo: Photo) {
        model.grid.enterImmersive(photo)
    }
}

//
//  AppDelegate+URLScheme.swift
//  ImageGallery
//
//  V6.142 (UI refactor 5/?): AppDelegate URL scheme 段抽 3 file 之三
//  原位置 ImageGalleryApp.swift L290-303
//  含 1 static func: handleOpenURL
//  V6.95.53: 解析 imagegallery://open?photoId=UUID → 持久化到 UserDefaults →
//    ContentView onAppear 读 → 切 sidebar + 滚动 + 选中
//

import AppKit
import os  // Logger.app

extension AppDelegate {
    // V6.155: private → internal — ImageGalleryApp.body .onOpenURL { url in AppDelegate.handleOpenURL(url) } 调
    //   V6.142 抽 file 时设 private 跟 V6.152 DetailView.formatDate / V6.154 MainSplitView 4 member 同漏
    //   (extension 跨 file 调, AppDelegate 私有 → ImageGalleryApp 不可见)
    static func handleOpenURL(_ url: URL) {
        guard url.scheme == "imagegallery" else { return }
        // 解析 host + query
        // imagegallery://open?photoId=UUID
        if url.host == "open",
           let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let photoId = components.queryItems?.first(where: { $0.name == "photoId" })?.value {
            // V6.95.53: 持久化到 UserDefaults — ContentView onAppear 读
            UserDefaults.standard.set(photoId, forKey: "V6.95.53.pendingPhotoId")
            Logger.app.info("V6.95.53: imagegallery://open?photoId=\(photoId, privacy: .public) — pending")
        }
    }

}

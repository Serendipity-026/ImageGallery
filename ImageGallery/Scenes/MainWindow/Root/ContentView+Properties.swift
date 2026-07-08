//
//  ContentView+Properties.swift
//  ImageGallery
//
//  V6.169.3: 修 Swift "Non-static property 'X' declared inside an extension cannot have a wrapper" 编译错
//    之前 V6.96.43.2 抽 ContentView+Properties 时 (1 抽 162 行), 把整个 struct body 抽到 extension ContentView
//    但 Swift 禁止 extension 跨 file 含 @State / @Query / @Environment / init (property wrapper)
//    9 @State + 4 @Query + 1 @Environment + 1 @State model + 1 let + 1 init 全部搬到主 file ContentView.swift
//    本 file 0 业务, 留头记录拆分史
//

import SwiftUI

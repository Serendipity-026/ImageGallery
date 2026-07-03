//
//  ImportViewModel+Properties.swift
//  ImageGallery
//
//  V6.169.1: 修 Swift "Extensions must not contain stored properties" 编译错
//    之前 +Properties.swift 含 4 stored (importProgress / importDuplicateCheck / pendingImportURLs / currentImportTask)
//    全部错放在 extension, Swift 编译禁止
//    4 stored 全部搬回 ImportViewModel.swift 主 file
//    本 file 0 业务段, 保留头记录拆分史
//

import Foundation

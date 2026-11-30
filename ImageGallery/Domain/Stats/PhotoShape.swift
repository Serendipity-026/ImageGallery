//
//  PhotoShape.swift
//  ImageGallery
//
//  形状分类，从 Photo.width/height 派生。
//  用于工具栏筛选按钮的「形状」维度（landscape/portrait/square）
//
//  - 「等号归 square」对齐 macOS Photos.app 行为
//

import SwiftUI

enum PhotoShape: String, CaseIterable, Identifiable, Hashable, Codable {
    case landscape  // width > height
    case portrait   // height > width
    case square     // width == height

    var id: String { rawValue }

    /// 边界判定：等号归 square（macOS Photos.app 行为）
    static func from(width: Int, height: Int) -> PhotoShape {
        if width > height { return .landscape }
        if height > width { return .portrait }
        return .square
    }

    /// Media without pixels (video, audio, documents, web links) has no shape.
    /// Returning nil keeps 0x0 from being reported as square.
    static func from(_ photo: Photo) -> PhotoShape? {
        guard photo.width > 0, photo.height > 0 else { return nil }
        return from(width: photo.width, height: photo.height)
    }

    /// Filled shape icon matching the derived orientation.
    var icon: String {
        switch self {
        case .landscape: return "rectangle.fill"
        case .portrait: return "rectangle.portrait.fill"
        case .square: return IconNames.squareFill
        @unknown default: return IconNames.squareFill
        }
    }

    var label: String {
        switch self {
        case .landscape: return Copy.photoShapeLandscape
        case .portrait: return Copy.photoShapePortrait
        case .square: return Copy.photoShapeSquare
        @unknown default: return Copy.photoShapeSquare
        }
    }
}

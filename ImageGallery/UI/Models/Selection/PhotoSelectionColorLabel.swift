//
//  PhotoSelectionColorLabel.swift
//  ImageGallery
//
//  一组照片共同的色标状态，供批量检查器、右键菜单与列表共用。
//

import Foundation

enum PhotoSelectionColorLabel: Equatable {
    case mixed
    case shared(String?)

    static func from(_ labels: [String?]) -> Self {
        guard let first = labels.first, labels.allSatisfy({ $0 == first }) else { return .mixed }
        return .shared(first)
    }

    func selecting(_ value: String?) -> String? {
        self == .shared(value) ? nil : value
    }
}

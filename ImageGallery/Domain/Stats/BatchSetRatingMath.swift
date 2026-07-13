//
//  BatchSetRatingMath.swift
//  ImageGallery
//
//  Pure batch rating loop helper.
//

import Foundation

enum BatchSetRatingMath {
    /// 批量设置评分，对每个 photo 调 apply closure。
    /// - Parameter rating: 要设置的 rating（0 = 清除，1-5 = 设置）
    /// - Parameter count: photos 数量
    /// - Parameter apply: (index, rating) -> Void  对每个 photo 调用一次
    static func applyRating(_ rating: Int, count: Int, apply: (Int, Int) -> Void) {
        for index in 0..<count {
            apply(index, rating)
        }
    }
}

//
//  ThumbnailPixelTiers.swift
//  ImageGallery
//
//  缩略图 / 预览像素分级的单一来源。
//  - 网格档位: 256 / 512 / 1024
//  - 查看器预览档位: 2048
//  - 磁盘缓存只保存网格档位与精确的 2048 预览档位。
//

import CoreGraphics

/// Single source of truth for the pixel sizes used by thumbnail and preview
/// decoding, and for the disk-cache policy that decides which renditions may be
/// persisted.
///
/// The disk cache stores one file per source and bucket. A rendition that does
/// not match a cacheable tier (for example an arbitrary zoom rendition between
/// 2048 and 4096 px) is decoded on demand and must not be read from or written
/// to the disk cache, otherwise a smaller rendition could be served where a
/// larger one was requested.
nonisolated enum ThumbnailPixelTiers {
    /// Smallest grid tier, also used for the imported thumbnail renditions.
    static let small: CGFloat = 256
    /// Default grid quality tier.
    static let medium: CGFloat = 512
    /// High grid quality tier; also the largest size persisted from the grid.
    static let large: CGFloat = 1024
    /// The exact viewer preview tier. This is the only viewer rendition that is
    /// persisted to disk.
    static let preview: CGFloat = 2_048

    /// Rounds a requested pixel size up to the disk-cache file bucket. Sizes
    /// above the preview tier keep the 256 px granularity so the key stays
    /// stable if the persisting policy ever changes.
    static func bucket(for size: CGFloat) -> Int {
        if size <= small { return Int(small) }
        if size <= medium { return Int(medium) }
        if size <= large { return Int(large) }
        if size <= preview { return Int(preview) }
        return Int(ceil(size / small) * small)
    }

    /// Whether a rendition of this size belongs in the disk cache. Every size
    /// up to `large`, plus the exact viewer preview, is persisted; in-between
    /// and larger zoom renditions are decoded on demand only.
    static func isDiskCacheable(_ maxPixelSize: CGFloat) -> Bool {
        maxPixelSize <= large || maxPixelSize == preview
    }
}

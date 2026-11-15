//
//  PhotoOrientation.swift
//  ImageGallery
//
//  EXIF orientation wrapper and file rewrite service.
//  Rotation writes a new orientation into the image file through ImageIO and
//  invalidates thumbnails that were rendered with the old orientation.
//

import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Wrapper around CGImagePropertyOrientation raw values. Orientation is stored in
/// the image file metadata, not in SwiftData.
/// 旋转角度枚举: 90° 增量旋转 + 水平/垂直 flip。
nonisolated enum PhotoOrientation: UInt32, CaseIterable, Sendable {
    case up = 1
    case down = 3
    case left = 8          // 逆时针 90° / 顺时针 270°
    case right = 6         // 顺时针 90° / 逆时针 270°
    case upMirrored = 2
    case downMirrored = 4
    case leftMirrored = 5  // 水平 flip
    case rightMirrored = 7 // 垂直 flip

    /// 顺时针 90° 增量旋转
    func rotated90Clockwise() -> PhotoOrientation {
        switch self {
        case .up: return .right
        case .right: return .down
        case .down: return .left
        case .left: return .up
        case .upMirrored: return .rightMirrored
        case .rightMirrored: return .downMirrored
        case .downMirrored: return .leftMirrored
        case .leftMirrored: return .upMirrored
        @unknown default: return .up
        }
    }

    /// 逆时针 90° 增量旋转
    func rotated90CounterClockwise() -> PhotoOrientation {
        switch self {
        case .up: return .left
        case .left: return .down
        case .down: return .right
        case .right: return .up
        case .upMirrored: return .leftMirrored
        case .leftMirrored: return .downMirrored
        case .downMirrored: return .rightMirrored
        case .rightMirrored: return .upMirrored
        @unknown default: return .up
        }
    }

    /// Horizontal flip toggles mirrored and non-mirrored variants without
    /// changing the rotation direction.
    var horizontalFlip: PhotoOrientation {
        switch self {
        case .up:           return .upMirrored
        case .upMirrored:   return .up
        case .down:         return .downMirrored
        case .downMirrored: return .down
        case .left:         return .leftMirrored
        case .leftMirrored: return .left
        case .right:         return .rightMirrored
        case .rightMirrored: return .right
        @unknown default: return .up
        }
    }
}

/// EXIF orientation 写入文件 + ThumbnailCache invalidate。
/// - 写入临时文件 (.rotate.tmp) + atomic rename, 防止写入失败损坏原图
/// - JPEG/HEIC/PNG 都用 CGImageDestination 重写 (lossy 重编码, 但 JPEG/HEIC 通常不可察觉)
/// - 旋转后必须 invalidate ThumbnailCache (旧 thumbnail 缓存是旧方向)
enum PhotoRotationService {
    struct Request: Sendable {
        let url: URL
        let orientation: PhotoOrientation
    }

    /// Rewrites image metadata and invalidates its thumbnails away from the
    /// main actor. File writes can be expensive for large JPEG/HEIC files, so
    /// callers await this batch before touching SwiftData/UI state.
    nonisolated static func applyOrientations(_ requests: [Request]) async -> [Bool] {
        let signpost = PerformanceSignposts.beginBatchRotation()
        defer { PerformanceSignposts.endBatchRotation(signpost) }

        return await Task.detached(priority: .userInitiated) {
            requests.map { request in
                guard !Task.isCancelled else { return false }
                let didApply = applyOrientation(request.orientation, to: request.url)
                if didApply {
                    invalidateThumbnail(for: request.url)
                }
                return didApply
            }
        }.value
    }

    nonisolated static func applyOrientation(_ orientation: PhotoOrientation, to url: URL) -> Bool {
        // Duplicate verification and backups require a stable read-only window.
        // A rotation must participate in the same gate as import/rename/delete.
        (try? LibraryBackupActivity.performFileMutation {
            rewriteOrientation(orientation, to: url)
        }) ?? false
    }

    nonisolated private static func rewriteOrientation(_ orientation: PhotoOrientation, to url: URL) -> Bool {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return false }
        // This writer emits one image. Never flatten an animated or multi-page
        // managed original into its first frame as a side effect of rotation.
        guard CGImageSourceGetCount(source) == 1 else { return false }
        // 确定文件类型 (跟原文件一致)
        guard let utType = UTType(filenameExtension: url.pathExtension.lowercased())?.identifier else { return false }
        // Each writer owns its temporary path; concurrent attempts must not
        // remove or replace another writer's intermediate file.
        let tmpURL = url.deletingLastPathComponent()
            .appendingPathComponent(".\(UUID().uuidString).rotate.tmp")
        defer { try? FileManager.default.removeItem(at: tmpURL) }
        guard let dest = CGImageDestinationCreateWithURL(tmpURL as CFURL, utType as CFString, 1, nil) else { return false }
        let metadata: [CFString: Any] = [
            kCGImagePropertyOrientation: orientation.rawValue
        ]
        CGImageDestinationAddImageFromSource(dest, source, 0, metadata as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return false }
        // atomic rename (replaceItemAt 保留 inode + permissions)
        do {
            _ = try FileManager.default.replaceItemAt(url, withItemAt: tmpURL)
            return true
        } catch {
            try? FileManager.default.removeItem(at: tmpURL)
            return false
        }
    }

    /// ThumbnailCache invalidate — 旋转后旧 thumbnail 缓存是旧方向。
    nonisolated static func invalidateThumbnail(for url: URL) {
        ThumbnailCache.shared.invalidate(url: url)
    }
}

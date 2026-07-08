//
//  PhotoEXIFReader.swift
//  ImageGallery
//
//  V6.459.9.16 (P1.5 EXIF 面板): 按需从图片文件读 EXIF dictionary
//
//  设计决策 (为什么不动 Photo @Model):
//    - V6.68 / V6.75 教训: SwiftData 加 EXIF stored 字段 (V3 lightweight / V2→V3 custom stage)
//      都触发 production init crash + test runner crash (SQLite ALTER TABLE 在 SwiftData
//      tooling 下不稳定)
//    - ImageGallerySchema.swift 明确写: "SwiftData 容忍 runtime Photo 字段集 ≠ V2 schema
//      字段集 (多余列忽略, 缺字段自动迁移)" — V6.75 决策保留 V2 schema
//    - EXIF 数据仅 Inspector 显示用, 不参与排序/筛选/搜索 → 不必存 DB
//    - 按需解析: Inspector 打开时 + 切照片时调一次, 内存峰值只持一张图 EXIF
//
//  解析范围 (Photos 真版 Inspector EXIF section):
//    - Camera Make + Model (合并: "Canon EOS R5")
//    - Lens Model
//    - Focal Length (mm)
//    - Aperture (f-number, "f/2.8")
//    - Shutter Speed ("1/200s")
//    - ISO Speed
//    - DateTimeOriginal + OffsetTimeOriginal (时区校正)
//
//  复用 ImageIO CGImageSourceCopyPropertiesAtIndex — 跟 ImageImporter / PhotoOrientation
//  / PhotoDetailViewModel 同 pattern, 三处 CGImageSourceCreateWithURL 一致
//  ImageIO 内部有 incremental cache, 第二次读同一文件走 cache (~5ms vs ~50ms 首次)
//
//  V6.459.9.16: 初始实现 — 纯函数 + Dictionary 缓存 (主线程单访问, 0 锁)
//  后续可扩展: 导入时写 .exif.json 旁路缓存 (P1.6+, V6.460+)
//
//  V6.459.9.16 关键: EXIF dict key 用字符串字面量 (ImageIO 二级 key 未公开 CFString 常量)
//  CFDictionary 接受 String 当 key (自动桥接到 CFString), 跟顶层 kCGImageProperty* 同 pattern
//

import Foundation
import ImageIO
import os

/// V6.459.9.16: 单张图片 EXIF 快照 (value type, 不可变)
///
/// 跟 macOS Photos 真版 Inspector EXIF section 字段对齐:
///   - camera: "Canon EOS R5" (make + model 合并去空格)
///   - lens: "RF 24-70mm F2.8 L IS USM"
///   - focalLength: "70mm"
///   - aperture: "f/2.8"
///   - shutterSpeed: "1/200s"
///   - iso: "ISO 400"
///   - takenAt: "2026-07-07 14:32:10" (带时区 offset 校正)
///
/// 所有 String 字段 nil = "—" 显示 (跟现有 inspectorSection 范式一致)
nonisolated struct PhotoEXIF: Equatable, Sendable {
    var camera: String?
    var lens: String?
    var focalLength: String?
    var aperture: String?
    var shutterSpeed: String?
    var iso: String?
    var takenAt: String?

    /// V6.459.9.16: 是否有任何字段 — Inspector 用此判断整个 EXIF section 是否显示
    ///   (老照片 / 截图 / 视频帧 可能完全无 EXIF → 整段不渲染)
    var isEmpty: Bool {
        camera == nil && lens == nil && focalLength == nil
            && aperture == nil && shutterSpeed == nil && iso == nil
            && takenAt == nil
    }
}

/// V6.459.9.16: EXIF 按需读取器 (静态入口 + Dictionary 缓存)
///
/// 静态 read(url:) 范式跟 PhotoOrientation.readEXIFOrientation (V6.22.1) 一致:
///   - 同步读 (CGImageSource 是 sync API), 放 background queue 调
///   - Dictionary 缓存防重复解析 (同一 url 多次 Inspector 切换)
///
/// 缓存策略: Dictionary<URL, PhotoEXIF>
///   - 单线程访问 (Inspector 解析 → 后台 task; UI 读 → 主线程 task 完成回调)
///
///   V6.459.9.16: 用 Dictionary 而非 NSCache, 因为:
///     1. PhotoEXIF 是 value type, NSCache 要求 Object class
///     2. 解析路径单一 (background detached → main @State 写回), 无并发
///     3. URL 是 Hashable, Dictionary 直接用
///
///   count 限制: 64 张 (~13KB), 超出清空重建 — Inspector 不会一帧切 64 张
nonisolated enum PhotoEXIFReader {
    /// V6.459.9.16: 解析失败诊断日志
    private static let exifLogger = Logger(subsystem: Log.subsystem, category: "imageIO")

    /// V6.459.9.16: 内存缓存 (Dictionary<URL, PhotoEXIF>)
    /// V6.461: lock 保护, 允许 Inspector 从 detached task 读取。
    private static let cache = OSAllocatedUnfairLock<[URL: PhotoEXIF]>(initialState: [:])

    /// V6.459.9.16: 同步读 EXIF — 必须从 background queue 调 (CGImageSource sync)
    ///
    /// 范式跟 PhotoOrientation.readEXIFOrientation (V6.22.1) 一致:
    ///   1. CGImageSourceCreateWithURL
    ///   2. CGImageSourceCopyPropertiesAtIndex (kCGImagePropertyExifDictionary)
    ///   3. extract → PhotoEXIF value
    ///
    /// - Parameter url: 图片文件 URL (Photo.fileURL)
    /// - Returns: PhotoEXIF 快照 (任何字段缺失 = nil)
    nonisolated static func read(url: URL) -> PhotoEXIF {
        if let cached = cache.withLock({ $0[url] }) {
            return cached
        }

        let exif = parseSync(url: url)
        if !exif.isEmpty {
            cache.withLock { cache in
                if cache.count >= 64 {
                    cache.removeAll(keepingCapacity: true)
                }
                cache[url] = exif
            }
        }
        return exif
    }

    /// V6.459.9.16: 清缓存 (供测试 / "刷新元数据" 按钮用)
    nonisolated static func clearCache() {
        cache.withLock { $0.removeAll(keepingCapacity: true) }
    }

    // MARK: - Private

    /// V6.460+ (refactor 拆): parseSync(url:) 薄壳 — 调 CGImageSource 读 properties, 走 parse(_:)
    ///   之前 V6.459.9.16 是 read + parse 一体化; 现在拆出后 parse(_:) 可独立单测, 无 round-trip
    nonisolated private static func parseSync(url: URL) -> PhotoEXIF {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        else {
            // V6.459.9.16: 静默返回 empty (截图 / RAW / 无 EXIF 都是正常情况, 不污染日志)
            //   仅 CGImageSource 真正失败 (文件损坏) 才 warn
            if CGImageSourceCreateWithURL(url as CFURL, nil) == nil {
                exifLogger.warning("PhotoEXIFReader.parseSync: CGImageSourceCreateWithURL 失败, url=\(url.path, privacy: .public)")
            }
            return PhotoEXIF()
        }
        return parse(properties)
    }

    /// V6.460+ (P0 fix, 2026-07-08): 纯函数 parser — 接受 CGImageSourceCopyPropertiesAtIndex 输出的 properties dict
    ///   直接解析, 不走 CGImageSource round-trip
    ///   - 之前 V6.459.9.16 parseSync(url:) 一体化 (读 + parse), 测试必须 round-trip 整路
    ///   - 现在拆出 parse(_:) 便于单测: 测试可构造 properties dict 直接验 reader 逻辑,
    ///     避开 ImageIO CGImageDestination 在合成小 JPEG 上偶尔 drop TIFF root 的固有 flake
    ///   - Make/Model 等 TIFF IFD0 顶层 field 跟 EXIF sub-IFD field 在两个 dict 里分别解析 (V6.460+ 真 bug fix)
    ///   - 用法: `let exif = PhotoEXIFReader.parse(properties)` (internal 暴露给 ImageGalleryTests)
    nonisolated static func parse(_ properties: [CFString: Any]) -> PhotoEXIF {
        // V6.459.9.16: EXIF dict key — ImageIO 二级 key 未公开 CFString 常量
        //   字符串字面量经 CFDictionary 桥接等价 (macOS 26 SDK 实测)
        //   范式: 跟 ImageIO CGImageSource 文档 §Reading Image Data 一致
        let keyLensModel: CFString = "LensModel" as CFString
        let keyFocalLength: CFString = "FocalLength" as CFString
        let keyFNumber: CFString = "FNumber" as CFString
        let keyExposureTime: CFString = "ExposureTime" as CFString
        let keyISOSpeedRatings: CFString = "ISOSpeedRatings" as CFString
        let keyDateTimeOriginal: CFString = "DateTimeOriginal" as CFString
        let keyOffsetTimeOriginal: CFString = "OffsetTimeOriginal" as CFString

        let exifDict = properties[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]

        var exif = PhotoEXIF()

        // Camera: "Canon EOS R5" = Make "Canon" + Model "EOS R5" 合并去重
        // V6.460+ (P0 真 bug fix, 2026-07-08): Make (TIFF 0x010F) + Model (TIFF 0x0110) 是 TIFF IFD0 标签,
        //   不在 EXIF sub-IFD 里 — 之前 V6.459.9.16 误从 exifDict 读 → 真实相机 JPEG 永远拿不到 camera 字段
        //   修: 读顶层 properties dict (CGImageSource 也可能包到 kCGImagePropertyTIFFDictionary 里,
        //     取决于 encoder — 兼容两种位置)
        let tiffDict = properties[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
        let makeRoot = trimNonEmpty(properties["Make" as CFString])
        let makeTiff = trimNonEmpty(tiffDict?["Make" as CFString])
        let modelRoot = trimNonEmpty(properties["Model" as CFString])
        let modelTiff = trimNonEmpty(tiffDict?["Model" as CFString])
        // V6.460+: 优先 root 位置 (canonical), fallback TIFF dict, fallback nil
        let make = makeRoot ?? makeTiff
        let model = modelRoot ?? modelTiff
        exif.camera = combineCamera(make: make, model: model)

        exif.lens = trimNonEmpty(exifDict[keyLensModel])

        // Focal length: EXIF 给 Double (mm), 显示 "70mm"
        if let focal = exifDict[keyFocalLength] as? Double, focal > 0 {
            exif.focalLength = formatFocalLength(focal)
        }

        // Aperture: EXIF 给 Double (f-number), 显示 "f/2.8"
        if let fNumber = exifDict[keyFNumber] as? Double, fNumber > 0 {
            exif.aperture = formatAperture(fNumber)
        }

        // Shutter: EXIF 给 Double (秒), 显示 "1/200s"
        if let exposure = exifDict[keyExposureTime] as? Double, exposure > 0 {
            exif.shutterSpeed = formatShutterSpeed(exposure)
        }

        // ISO: EXIF 给 [Int] (多 ISO), 取第一个
        if let isoArray = exifDict[keyISOSpeedRatings] as? [Int], let first = isoArray.first, first > 0 {
            exif.iso = "ISO \(first)"
        } else if let isoSingle = exifDict[keyISOSpeedRatings] as? Int, isoSingle > 0 {
            exif.iso = "ISO \(isoSingle)"
        }

        // DateTimeOriginal + OffsetTimeOriginal
        if let dateTimeOriginal = trimNonEmpty(exifDict[keyDateTimeOriginal]) {
            let offset = trimNonEmpty(exifDict[keyOffsetTimeOriginal])
            exif.takenAt = formatDateTime(dateTimeOriginal, offset: offset)
        }

        return exif
    }

    /// V6.459.9.16: "Canon" + "EOS R5" → "Canon EOS R5"
    /// V6.460+ (P0 真 bug fix): 修 dedup 逻辑 — 之前 V6.459.9.16 用 `model.localizedCaseInsensitiveContains(make)` 误判
    ///   长 make (e.g. "NIKON CORPORATION") 永远不在短 model (e.g. "NIKON D850") 里 substring match,
    ///   所以 NIKON CORPORATION + NIKON D850 显示成 "NIKON CORPORATION NIKON D850" 重复 (跟 Photos 真版不符)
    ///   正确算法: 取 make 的"品牌短词"(首个空格前) 跟 model 开头单词比较
    ///     - "NIKON CORPORATION" → 短词 "NIKON"; "NIKON D850" hasPrefix "NIKON " → model-only
    ///     - "Canon Inc." → 短词 "Canon"; "Canon EOS R5" hasPrefix "Canon " → model-only
    ///     - "Canon" + "EOS R5" → "Canon" 没空格, 短词 "Canon", "EOS R5" 无前缀 → "Canon EOS R5"
    ///     - "Sony" + "ILCE-7M3" → "Sony" vs "ILCE" 无共同 → "Sony ILCE-7M3"
    private static func combineCamera(make: String?, model: String?) -> String? {
        switch (make, model) {
        case (nil, nil): return nil
        case (let m?, nil): return m
        case (nil, let m?): return m
        case (let make?, let model?):
            // V6.460+ (P0 fix 配套): 取 make 首个空格分隔词作为品牌短词
            let makeShortBrand = make.prefix(while: { !$0.isWhitespace })
            if !makeShortBrand.isEmpty,
               model.range(of: "^" + makeShortBrand.lowercased() + " ",
                           options: [.regularExpression, .caseInsensitive]) != nil {
                // Photos 真版: model 已经是完整相机名, drop make 重名部分
                return model
            }
            return "\(make) \(model)"
        }
    }

    /// V6.459.9.16: 焦距 70.0 → "70mm", 70.5 → "70.5mm"
    /// 整数值省略小数 (Photos 真版习惯)
    private static func formatFocalLength(_ value: Double) -> String {
        if value.truncatingRemainder(dividingBy: 1) == 0 {
            return "\(Int(value))mm"
        }
        return String(format: "%.1fmm", value)
    }

    /// V6.459.9.16: f-number 2.8 → "f/2.8"
    /// Photos 真版格式: f/2.8 (无空格, 小写 f)
    private static func formatAperture(_ value: Double) -> String {
        if value.truncatingRemainder(dividingBy: 1) == 0 {
            return "f/\(Int(value))"
        }
        return String(format: "f/%.1f", value)
    }

    /// V6.459.9.16: 快门速度格式化
    ///   - 1/200 → "1/200s" (Photos 真版带 s 后缀)
    ///   - 2.5 ("2.5秒") → "2.5\"" (引号 = 摄影师范式, Photos 真版也用引号)
    ///   - 1/8000 → "1/8000s"
    private static func formatShutterSpeed(_ value: Double) -> String {
        if value >= 1.0 {
            // 长曝光: 2.5 → "2.5\""
            if value.truncatingRemainder(dividingBy: 1) == 0 {
                return "\(Int(value))\""
            }
            return String(format: "%.1f\"", value)
        } else {
            // 高速快门: 1/200
            let denominator = Int((1.0 / value).rounded())
            return "1/\(denominator)s"
        }
    }

    /// V6.459.9.16: EXIF DateTimeOriginal "2026:07:07 14:32:10" → "2026-07-07 14:32:10" + offset
    /// Photos 真版: 带时区显示 "2026-07-07 14:32:10 +08:00"
    private static func formatDateTime(_ exifDate: String, offset: String?) -> String {
        // EXIF 格式 "YYYY:MM:DD HH:MM:SS" — 替换前两个分隔符为 "-"
        let normalized = exifDate.replacingOccurrences(of: ":", with: "-", options: [], range: exifDate.startIndex..<exifDate.index(exifDate.startIndex, offsetBy: 10))
        if let offset = offset {
            return "\(normalized) \(offset)"
        }
        return normalized
    }

    /// V6.459.9.16: trim + nil-if-empty (CGImageSource 返回 "" 也算缺失)
    private static func trimNonEmpty(_ value: Any?) -> String? {
        guard let s = value as? String else { return nil }
        let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

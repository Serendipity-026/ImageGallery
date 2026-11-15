//
//  PhotoEXIFReader.swift
//  ImageGallery
//
//  On-demand EXIF reader for the Inspector.
//
//  EXIF is not stored in SwiftData: it is display-only metadata, does not
//  participate in sort/filter/search, and can be parsed when the Inspector
//  opens or changes selection.
//
//  Parsed fields:
//    - Camera Make + Model (合并: "Canon EOS R5")
//    - Lens Model
//    - Focal Length (mm)
//    - Aperture (f-number, "f/2.8")
//    - Shutter Speed ("1/200s")
//    - ISO Speed
//    - DateTimeOriginal + OffsetTimeOriginal (时区校正)
//
//  ImageIO's CGImageSourceCopyPropertiesAtIndex returns both top-level TIFF
//  fields and the nested EXIF dictionary. Some nested EXIF keys are only
//  available as string literals, bridged to CFString.
//

import Foundation
import ImageIO
import os

/// Single-image EXIF snapshot.
///
/// Fields align with the macOS Photos Inspector EXIF section:
///   - camera: "Canon EOS R5" (make + model 合并去空格)
///   - lens: "RF 24-70mm F2.8 L IS USM"
///   - focalLength: "70mm"
///   - aperture: "f/2.8"
///   - shutterSpeed: "1/200s"
///   - iso: "ISO 400"
///   - takenAt: "2026-07-07 14:32:10" (带时区 offset 校正)
///
/// 所有 String 字段 nil = "—" 显示。
nonisolated struct PhotoEXIF: Equatable, Sendable {
    var camera: String?
    var lens: String?
    var focalLength: String?
    var aperture: String?
    var shutterSpeed: String?
    var iso: String?
    var takenAt: String?

    // Typed/raw values persisted by V3. Presentation strings above remain for
    // compatibility with the existing Inspector while it transitions to the
    // persistent metadata truth source.
    var focalLengthMM: Double?
    var apertureFNumber: Double?
    var exposureSeconds: Double?
    var isoValue: Int?
    var originalDateTimeText: String?
    var originalTimeZoneOffsetText: String?

    /// Whether any EXIF field is available for rendering.
    var isEmpty: Bool {
        camera == nil && lens == nil && focalLength == nil
            && aperture == nil && shutterSpeed == nil && iso == nil
            && takenAt == nil && originalDateTimeText == nil
    }
}

/// On-demand EXIF reader with a small URL-based cache.
/// CGImageSource is synchronous, so callers should invoke read(url:) off the
/// main thread. The cache is lock-protected for detached Inspector reads.
nonisolated enum PhotoEXIFReader {
    /// 解析失败诊断日志。
    private static let exifLogger = Logger(subsystem: Log.subsystem, category: "imageIO")

    /// Small in-memory cache keyed by image URL.
    private static let cache = OSAllocatedUnfairLock<[URL: PhotoEXIF]>(initialState: [:])

    /// Synchronously reads EXIF metadata from an image URL.
    ///
    /// Flow:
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

    /// Clears cached EXIF snapshots.
    nonisolated static func clearCache() {
        cache.withLock { $0.removeAll(keepingCapacity: true) }
    }

    // MARK: - Private

    /// Thin ImageIO shell that reads properties and delegates parsing.
    nonisolated private static func parseSync(url: URL) -> PhotoEXIF {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        else {
            // Missing EXIF is normal; only log if ImageIO cannot create a source.
            if CGImageSourceCreateWithURL(url as CFURL, nil) == nil {
                exifLogger.warning("PhotoEXIFReader.parseSync: CGImageSourceCreateWithURL 失败, url=\(url.path, privacy: .private)")
            }
            return PhotoEXIF()
        }
        return parse(properties)
    }

    /// Pure parser for ImageIO properties dictionaries.
    /// Tests can build the dictionary directly instead of round-tripping through
    /// CGImageDestination, which may omit TIFF roots in synthetic JPEGs.
    nonisolated static func parse(_ properties: [CFString: Any]) -> PhotoEXIF {
        // ImageIO does not expose constants for these nested EXIF keys.
        let keyLensModel: CFString = "LensModel" as CFString
        let keyFocalLength: CFString = "FocalLength" as CFString
        let keyFNumber: CFString = "FNumber" as CFString
        let keyExposureTime: CFString = "ExposureTime" as CFString
        let keyISOSpeedRatings: CFString = "ISOSpeedRatings" as CFString
        let keyDateTimeOriginal: CFString = "DateTimeOriginal" as CFString
        let keyOffsetTimeOriginal: CFString = "OffsetTimeOriginal" as CFString

        let exifDict = properties[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]

        var exif = PhotoEXIF()

        // Camera Make/Model are TIFF IFD0 fields. ImageIO may expose them at the
        // root or inside kCGImagePropertyTIFFDictionary depending on the encoder.
        let tiffDict = properties[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
        let makeRoot = trimNonEmpty(properties["Make" as CFString])
        let makeTiff = trimNonEmpty(tiffDict?["Make" as CFString])
        let modelRoot = trimNonEmpty(properties["Model" as CFString])
        let modelTiff = trimNonEmpty(tiffDict?["Model" as CFString])
        // Prefer root values, then fall back to TIFF dictionary values.
        let make = makeRoot ?? makeTiff
        let model = modelRoot ?? modelTiff
        exif.camera = combineCamera(make: make, model: model)

        exif.lens = trimNonEmpty(exifDict[keyLensModel])

        // Focal length: EXIF 给 Double (mm), 显示 "70mm"
        if let focal = exifDict[keyFocalLength] as? Double, focal > 0, focal < Double(Int.max) {
            exif.focalLengthMM = focal
            exif.focalLength = formatFocalLength(focal)
        }

        // Aperture: EXIF 给 Double (f-number), 显示 "f/2.8"
        if let fNumber = exifDict[keyFNumber] as? Double, fNumber > 0, fNumber < Double(Int.max) {
            exif.apertureFNumber = fNumber
            exif.aperture = formatAperture(fNumber)
        }

        // Shutter: EXIF 给 Double (秒), 显示 "1/200s"
        if let exposure = exifDict[keyExposureTime] as? Double, exposure > 0,
           exposure < Double(Int.max), (1 / exposure).isFinite, (1 / exposure).rounded() < Double(Int.max) {
            exif.exposureSeconds = exposure
            exif.shutterSpeed = formatShutterSpeed(exposure)
        }

        // ISO: EXIF 给 [Int] (多 ISO), 取第一个
        if let isoArray = exifDict[keyISOSpeedRatings] as? [Int], let first = isoArray.first, first > 0 {
            exif.isoValue = first
            exif.iso = "ISO \(first)"
        } else if let isoSingle = exifDict[keyISOSpeedRatings] as? Int, isoSingle > 0 {
            exif.isoValue = isoSingle
            exif.iso = "ISO \(isoSingle)"
        }

        // DateTimeOriginal + OffsetTimeOriginal
        if let dateTimeOriginal = trimNonEmpty(exifDict[keyDateTimeOriginal]) {
            let offset = trimNonEmpty(exifDict[keyOffsetTimeOriginal])
            exif.originalDateTimeText = dateTimeOriginal
            exif.originalTimeZoneOffsetText = offset
            exif.takenAt = formatDateTime(dateTimeOriginal, offset: offset)
        }

        return exif
    }

    /// Combines camera make and model while avoiding duplicated brand prefixes.
    /// Examples: "NIKON CORPORATION" + "NIKON D850" becomes "NIKON D850";
    /// "Canon" + "EOS R5" becomes "Canon EOS R5".
    private static func combineCamera(make: String?, model: String?) -> String? {
        switch (make, model) {
        case (nil, nil): return nil
        case (let m?, nil): return m
        case (nil, let m?): return m
        case (let make?, let model?):
            // Compare the first make token against the model prefix.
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

    /// 焦距 70.0 → "70mm", 70.5 → "70.5mm"。
    /// 整数值省略小数 (Photos 真版习惯)
    private static func formatFocalLength(_ value: Double) -> String {
        if value.truncatingRemainder(dividingBy: 1) == 0 {
            return "\(Int(value))mm"
        }
        return String(format: "%.1fmm", value)
    }

    /// f-number 2.8 → "f/2.8"。
    /// Photos 真版格式: f/2.8 (无空格, 小写 f)
    private static func formatAperture(_ value: Double) -> String {
        if value.truncatingRemainder(dividingBy: 1) == 0 {
            return "f/\(Int(value))"
        }
        return String(format: "f/%.1f", value)
    }

    /// 快门速度格式化。
    ///   - 1/200 → "1/200s" (Photos 真版带 s 后缀)
    ///   - 2.5 ("2.5秒") → "2.5\"" (长曝光用引号)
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

    /// EXIF DateTimeOriginal "2026:07:07 14:32:10" → "2026-07-07 14:32:10" + offset.
    /// Photos 真版: 带时区显示 "2026-07-07 14:32:10 +08:00"
    private static func formatDateTime(_ exifDate: String, offset: String?) -> String {
        guard exifDate.count >= 10 else { return exifDate }
        // EXIF 格式 "YYYY:MM:DD HH:MM:SS" — 替换前两个分隔符为 "-"
        let normalized = exifDate.replacingOccurrences(of: ":", with: "-", options: [], range: exifDate.startIndex..<exifDate.index(exifDate.startIndex, offsetBy: 10))
        if let offset = offset {
            return "\(normalized) \(offset)"
        }
        return normalized
    }

    /// Trims strings and treats empty values as missing.
    private static func trimNonEmpty(_ value: Any?) -> String? {
        guard let s = value as? String else { return nil }
        let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

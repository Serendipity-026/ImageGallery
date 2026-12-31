//
//  SlideshowInterval.swift
//  ImageGallery
//
//  Persistent, viewer-facing slideshow advance interval.
//
//  Mirrors the macOS Photos presets (1/3/5/10 seconds). The raw value is the
//  interval in whole seconds so persistence stays a plain Int and the
//  nanoseconds conversion has a single source of truth.
//

import Foundation

/// How long each photo stays on screen before the slideshow advances.
enum SlideshowInterval: Int, CaseIterable, Identifiable {
    case oneSecond = 1
    case threeSeconds = 3
    case fiveSeconds = 5
    case tenSeconds = 10

    static let defaultValue: Self = .threeSeconds

    var id: Int { rawValue }

    /// Interval in whole seconds.
    var seconds: Double { Double(rawValue) }

    /// Interval in nanoseconds for `Task.sleep(nanoseconds:)`.
    var nanoseconds: UInt64 { UInt64(rawValue) * TimeConstants.nanosecondsPerSecond }

    var label: String {
        switch self {
        case .oneSecond:    return Copy.Settings.slideshowIntervalOneSecond
        case .threeSeconds: return Copy.Settings.slideshowIntervalThreeSeconds
        case .fiveSeconds:  return Copy.Settings.slideshowIntervalFiveSeconds
        case .tenSeconds:   return Copy.Settings.slideshowIntervalTenSeconds
        }
    }
}

//
//  FilmstripDensity.swift
//  ImageGallery
//
//  Persistent, viewer-facing density preference.
//

import Foundation

/// The persistent density selected for the viewer filmstrip.
///
/// This lives outside the view hierarchy because it is shared by settings,
/// backup/restore, and the photo viewer.
enum FilmstripDensity: String, CaseIterable, Identifiable {
    case compact
    case comfortable

    static let defaultValue: Self = .compact

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .compact:
            String(localized: "viewerFilmstripDensityCompact", defaultValue: "紧凑")
        case .comfortable:
            String(localized: "viewerFilmstripDensityComfortable", defaultValue: "舒展")
        }
    }
}

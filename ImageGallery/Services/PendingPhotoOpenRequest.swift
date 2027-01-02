//
//  PendingPhotoOpenRequest.swift
//  ImageGallery
//
//  Persists pending photo-open requests across window creation and app launches.
//

import Foundation

nonisolated enum PendingPhotoOpenRequest: Codable, Equatable, Sendable {
    case photoID(UUID)
    case managedFileURL(URL)
}

nonisolated enum PendingPhotoOpenRequestStore {
    private static let requestKey = "pendingPhotoOpenRequest"
    private static let legacyPhotoIDKey = "V6.95.53.pendingPhotoId"

    static func save(
        _ request: PendingPhotoOpenRequest,
        defaults: UserDefaults = AppRuntimeEnvironment.userDefaults()
    ) {
        guard let data = try? JSONEncoder().encode(request) else { return }
        defaults.set(data, forKey: requestKey)
        defaults.removeObject(forKey: legacyPhotoIDKey)
    }

    static func consume(
        defaults: UserDefaults = AppRuntimeEnvironment.userDefaults()
    ) -> PendingPhotoOpenRequest? {
        defer { clear(defaults: defaults) }

        if let data = defaults.data(forKey: requestKey),
            let request = try? JSONDecoder().decode(PendingPhotoOpenRequest.self, from: data)
        {
            return request
        }

        guard let legacyValue = defaults.string(forKey: legacyPhotoIDKey) else {
            return nil
        }
        if let id = UUID(uuidString: legacyValue) {
            return .photoID(id)
        }
        if let url = URL(string: legacyValue), url.isFileURL {
            return .managedFileURL(url)
        }
        return nil
    }

    static func clear(
        defaults: UserDefaults = AppRuntimeEnvironment.userDefaults()
    ) {
        defaults.removeObject(forKey: requestKey)
        defaults.removeObject(forKey: legacyPhotoIDKey)
    }
}

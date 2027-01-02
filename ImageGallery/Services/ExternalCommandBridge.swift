//
//  ExternalCommandBridge.swift
//  ImageGallery
//
//  Typed external requests bridged from AppKit / Apple Events to the SwiftUI window model.
//

import Foundation

/// Typed requests crossing from AppKit/Apple Events into the active SwiftUI
/// main-window model. NotificationCenter is only the transport; callers and
/// receivers never exchange stringly typed userInfo dictionaries.
nonisolated enum ExternalCommandRequest: Equatable, Sendable {
    case openManagedFile(URL)
    case selectPhoto(UUID)
    case importFiles([URL])
    case importWebImages([WebImageImportRequest], id: UUID)
    case importWebPage(WebPageImportRequest, id: UUID)
    case search(String)
    case createFolder(String)
    case addTag(String)
    case setRating(Int)
}

nonisolated enum ExternalCommandBridge {
    static let requestNotification = Notification.Name(
        "com.iridescent.ImageGallery.externalCommandRequest"
    )

    static func post(_ request: ExternalCommandRequest) {
        NotificationCenter.default.post(
            name: requestNotification,
            object: request
        )
    }
}

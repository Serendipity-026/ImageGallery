import AppKit
import Foundation
import SafariServices

/// Receives explicit image-collection requests from the Safari extension and
/// hands them to the containing app through its narrowly scoped URL route.
final class SafariWebExtensionHandler: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        let request = context.inputItems.first as? NSExtensionItem
        let message = request?.userInfo?[SFExtensionMessageKey] as? [String: Any]
        let response = NSExtensionItem()

        // Only the three documented keys may reach the native host.
        guard let message,
              Set(message.keys).isSubset(of: ["imageURL", "pageURL", "batchId"]),
              let imageURLString = message["imageURL"] as? String,
              imageURLString.utf8.count <= 2_048,
              let imageURL = URL(string: imageURLString),
              WebCollectionURL.isSupportedRemoteURL(imageURL) else {
            response.userInfo = [SFExtensionMessageKey: ["accepted": false, "reason": "invalid-image-or-message"]]
            context.completeRequest(returningItems: [response], completionHandler: nil)
            return
        }

        guard message["batchId"] == nil || message["batchId"] is String,
              message["pageURL"] == nil || message["pageURL"] is String else {
            response.userInfo = [SFExtensionMessageKey: ["accepted": false, "reason": "invalid-field-type"]]
            context.completeRequest(returningItems: [response], completionHandler: nil)
            return
        }
        let batchID = message["batchId"] as? String
        if let batchID = batchID {
            guard batchID.utf8.count <= 64, UUID(uuidString: batchID) != nil else {
                response.userInfo = [SFExtensionMessageKey: ["accepted": false, "reason": "invalid-batch-id"]]
                context.completeRequest(returningItems: [response], completionHandler: nil)
                return
            }
        }

        let pageURLString = message["pageURL"] as? String
        guard (pageURLString?.utf8.count ?? 0) <= 2_048 else {
            response.userInfo = [SFExtensionMessageKey: ["accepted": false, "reason": "invalid-page-url"]]
            context.completeRequest(returningItems: [response], completionHandler: nil)
            return
        }
        let pageURL = pageURLString.flatMap(URL.init(string:))
        guard (pageURLString == nil || pageURL != nil),
              pageURL.map(WebCollectionURL.isSupportedRemoteURL) ?? true,
              let destination = WebCollectionURL.importURL(
                  imageURL: imageURL,
                  pageURL: pageURL,
                  batchID: batchID
              ) else {
            response.userInfo = [SFExtensionMessageKey: ["accepted": false, "reason": "invalid-page-url"]]
            context.completeRequest(returningItems: [response], completionHandler: nil)
            return
        }

        let opened = NSWorkspace.shared.open(destination)
        let result: [String: Any] = opened ? ["accepted": true] : ["accepted": false, "reason": "open-failed"]
        response.userInfo = [SFExtensionMessageKey: result]
        context.completeRequest(returningItems: [response], completionHandler: nil)
    }
}

private enum WebCollectionURL {
    /// The policy source is compiled into both targets, so the extension and
    /// the app cannot drift apart on host, port, scheme or URL-length rules.
    static func isSupportedRemoteURL(_ url: URL) -> Bool {
        RemoteImageHostPolicy.isAllowed(url)
    }

    static func importURL(imageURL: URL, pageURL: URL?, batchID: String?) -> URL? {
        var components = URLComponents()
        components.scheme = "imagegallery"
        components.host = "web-import"
        components.queryItems = [URLQueryItem(name: "imageURL", value: imageURL.absoluteString)]
        if let pageURL {
            components.queryItems?.append(URLQueryItem(name: "pageURL", value: pageURL.absoluteString))
        }
        if let batchID {
            components.queryItems?.append(URLQueryItem(name: "batchId", value: batchID))
        }
        return components.url
    }
}

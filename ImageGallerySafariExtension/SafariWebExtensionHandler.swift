import AppKit
import SafariServices

/// Receives explicit image-collection requests from the Safari extension and
/// hands them to the containing app through its narrowly scoped URL route.
final class SafariWebExtensionHandler: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        let request = context.inputItems.first as? NSExtensionItem
        let message = request?.userInfo?[SFExtensionMessageKey] as? [String: Any]
        let response = NSExtensionItem()

        guard let imageURLString = message?["imageURL"] as? String,
              let imageURL = URL(string: imageURLString),
              WebCollectionURL.isSupportedRemoteURL(imageURL) else {
            response.userInfo = [SFExtensionMessageKey: ["accepted": false]]
            context.completeRequest(returningItems: [response], completionHandler: nil)
            return
        }

        let pageURL = (message?["pageURL"] as? String).flatMap(URL.init(string:))
        guard pageURL.map(WebCollectionURL.isSupportedRemoteURL) ?? true,
              let destination = WebCollectionURL.importURL(imageURL: imageURL, pageURL: pageURL) else {
            response.userInfo = [SFExtensionMessageKey: ["accepted": false]]
            context.completeRequest(returningItems: [response], completionHandler: nil)
            return
        }

        let opened = NSWorkspace.shared.open(destination)
        response.userInfo = [SFExtensionMessageKey: ["accepted": opened]]
        context.completeRequest(returningItems: [response], completionHandler: nil)
    }
}

private enum WebCollectionURL {
    static func isSupportedRemoteURL(_ url: URL) -> Bool {
        url.scheme?.lowercased() == "https" && url.host != nil
    }

    static func importURL(imageURL: URL, pageURL: URL?) -> URL? {
        var components = URLComponents()
        components.scheme = "imagegallery"
        components.host = "web-import"
        components.queryItems = [URLQueryItem(name: "imageURL", value: imageURL.absoluteString)]
        if let pageURL {
            components.queryItems?.append(URLQueryItem(name: "pageURL", value: pageURL.absoluteString))
        }
        return components.url
    }
}

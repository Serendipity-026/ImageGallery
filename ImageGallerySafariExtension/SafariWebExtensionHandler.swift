import AppKit
import SafariServices

/// Receives explicit image-collection requests from the Safari extension and
/// hands them to the containing app through its narrowly scoped URL route.
final class SafariWebExtensionHandler: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        let request = context.inputItems.first as? NSExtensionItem
        let message = request?.userInfo?[SFExtensionMessageKey] as? [String: Any]
        let response = NSExtensionItem()

        // Only the two documented keys may reach the native host.
        guard let message,
              Set(message.keys).isSubset(of: ["imageURL", "pageURL"]),
              let imageURLString = message["imageURL"] as? String,
              imageURLString.utf8.count <= 2_048,
              let imageURL = URL(string: imageURLString),
              WebCollectionURL.isSupportedRemoteURL(imageURL) else {
            response.userInfo = [SFExtensionMessageKey: ["accepted": false]]
            context.completeRequest(returningItems: [response], completionHandler: nil)
            return
        }

        let pageURLString = message["pageURL"] as? String
        guard (pageURLString?.utf8.count ?? 0) <= 2_048 else {
            response.userInfo = [SFExtensionMessageKey: ["accepted": false]]
            context.completeRequest(returningItems: [response], completionHandler: nil)
            return
        }
        let pageURL = pageURLString.flatMap(URL.init(string:))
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
    /// Mirrors `RemoteImageHostPolicy` in the app target. The extension is a
    /// separate build target, so the two rules must be kept in sync by hand.
    static func isSupportedRemoteURL(_ url: URL) -> Bool {
        guard url.absoluteString.utf8.count <= 2_048,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.scheme?.lowercased() == "https",
              components.user == nil,
              components.password == nil,
              var host = components.host?.lowercased(),
              !host.isEmpty else { return false }
        if host.hasSuffix(".") { host.removeLast() }
        if let port = components.port, port != 443 { return false }
        let blockedHosts: Set<String> = ["localhost", "metadata.google.internal", "metadata.goog"]
        let blockedSuffixes = [
            ".localhost", ".local", ".internal", ".home.arpa",
            ".onion", ".test", ".example", ".invalid"
        ]
        if blockedHosts.contains(host)
            || blockedSuffixes.contains(where: { host.hasSuffix($0) }) { return false }
        let numeric = Set("0123456789.")
        // Reject every IP literal, including integer/hex/octal encodings.
        return !host.contains("0x") && !host.allSatisfy { numeric.contains($0) }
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

import Foundation

/// Turns one native-messaging frame into the app's `imagegallery://` collection
/// route.
///
/// The host deliberately cannot download anything. It rebuilds the same URL the
/// Safari handler opens and hands it to LaunchServices, so the Chromium path
/// adds no new trust boundary: the app still parses the route strictly and
/// still asks the user before any download or library write (see SECURITY.md).
///
/// Validation mirrors `SafariWebExtensionHandler` and reuses
/// `Shared/RemoteImageHostPolicy.swift`, which is the single source of truth for
/// scheme, port, host and URL-length rules in every process.
enum WebImportMessageHandler {
    struct Outcome {
        /// JSON object returned to the extension.
        let payload: [String: Any]
        /// Set only when the message produced a route worth opening.
        let destination: URL?
    }

    /// Only the three documented keys may reach the app, exactly as on Safari.
    static let allowedKeys: Set<String> = ["imageURL", "pageURL", "batchId"]
    static let maximumValueByteCount = RemoteImageHostPolicy.maximumURLLength
    static let maximumBatchIDByteCount = 64

    static func outcome(forJSON payload: Data) -> Outcome {
        guard let object = try? JSONSerialization.jsonObject(with: payload),
              let message = object as? [String: Any] else {
            return rejection("malformed-message")
        }
        return outcome(for: message)
    }

    static func outcome(for message: [String: Any]) -> Outcome {
        if message["type"] as? String == "webpage" {
            guard Set(message.keys).isSubset(of: ["type", "pageURL", "title", "coverURL"]),
                  let raw = message["pageURL"] as? String, let page = URL(string: raw), RemoteImageHostPolicy.isAllowed(page),
                  let title = message["title"] as? String, title.utf8.count <= 512 else { return rejection("unsupported-page-url") }
            var items = [URLQueryItem(name: "pageURL", value: raw), URLQueryItem(name: "title", value: title)]
            if let value = message["coverURL"] {
                guard let rawCover = value as? String, let cover = URL(string: rawCover), RemoteImageHostPolicy.isAllowed(cover) else { return rejection("unsupported-image-url") }
                items.append(URLQueryItem(name: "coverURL", value: rawCover))
            }
            var components = URLComponents()
            components.scheme = "imagegallery"; components.host = "web-page-import"; components.queryItems = items
            guard let destination = components.url else { return rejection("unroutable-request") }
            return Outcome(payload: ["accepted": true, "destination": destination.absoluteString], destination: destination)
        }
        guard Set(message.keys).isSubset(of: allowedKeys) else {
            return rejection("unknown-key")
        }

        guard let imageURLString = message["imageURL"] as? String,
              imageURLString.utf8.count <= maximumValueByteCount,
              let imageURL = URL(string: imageURLString),
              RemoteImageHostPolicy.isAllowed(imageURL) else {
            return rejection("unsupported-image-url")
        }

        var batchID: String?
        if let rawBatchID = message["batchId"] {
            guard let value = rawBatchID as? String,
                  value.utf8.count <= maximumBatchIDByteCount,
                  UUID(uuidString: value) != nil else {
                return rejection("invalid-batch-id")
            }
            batchID = value
        }

        var pageURL: URL?
        if let rawPageURL = message["pageURL"] {
            guard let value = rawPageURL as? String,
                  value.utf8.count <= maximumValueByteCount,
                  let parsed = URL(string: value),
                  RemoteImageHostPolicy.isAllowed(parsed) else {
                return rejection("unsupported-page-url")
            }
            pageURL = parsed
        }

        guard let destination = importURL(imageURL: imageURL, pageURL: pageURL, batchID: batchID) else {
            return rejection("unroutable-request")
        }
        return Outcome(
            payload: ["accepted": true, "destination": destination.absoluteString],
            destination: destination
        )
    }

    /// Matches the query contract in `AppDelegate.webImageImportRequest`, which
    /// accepts exactly these keys and rejects duplicates and oversized values.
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

    static func rejection(_ reason: String) -> Outcome {
        Outcome(payload: ["accepted": false, "reason": reason], destination: nil)
    }

    /// Serializes the reply frame. `opened` is nil when there was nothing to
    /// open, so a rejection carries no misleading success flag.
    static func responseData(for outcome: Outcome, opened: Bool?) throws -> Data {
        var payload = outcome.payload
        if let opened {
            payload["opened"] = opened
        }
        return try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
    }
}

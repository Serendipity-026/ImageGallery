import Foundation

/// Pure-string validation for every remote image URL. Compiled into both the
/// app and Safari extension targets, then run when a request is constructed,
/// before each download, and on every redirect hop.
///
/// This deliberately blocks all IP-literal hosts (including integer, octal and
/// hexadecimal forms), non-default ports, embedded credentials and reserved
/// local/special-use suffixes. DNS rebinding — a public hostname that resolves
/// to a private address at connection time — is a documented residual risk;
/// see SECURITY.md.
nonisolated enum RemoteImageHostPolicy {
    static let maximumURLLength = 2_048
    static let maximumRedirects = 3

    private static let blockedHosts: Set<String> = [
        "localhost",
        "metadata.google.internal",
        "metadata.goog",
        "instance-data",
        "instance-data.ec2.internal"
    ]

    private static let blockedHostSuffixes: [String] = [
        ".localhost",
        ".local",
        ".internal",
        ".home.arpa",
        ".onion",
        ".test",
        ".example",
        ".invalid"
    ]

    private static let hostCharacters = Set("abcdefghijklmnopqrstuvwxyz0123456789.-")
    private static let numericCharacters = Set("0123456789.")

    static func isAllowed(_ url: URL) -> Bool {
        guard url.absoluteString.utf8.count <= maximumURLLength,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.scheme?.lowercased() == "https",
              components.user == nil,
              components.password == nil,
              let host = normalizedHost(components.host) else { return false }

        // A non-default port turns the request into a generic port probe.
        if let port = components.port, port != 443 { return false }
        guard !blockedHosts.contains(host),
              !blockedHostSuffixes.contains(where: { host.hasSuffix($0) }) else { return false }

        // Any all-numeric host is an IP literal or an integer-encoded address
        // (2130706433, 0177.0.0.1, 0x7f000001). None is a valid image host.
        if host.allSatisfy({ numericCharacters.contains($0) }) || host.contains("0x") {
            return false
        }
        return true
    }

    private static func normalizedHost(_ raw: String?) -> String? {
        guard var host = raw?.lowercased(), !host.isEmpty else { return nil }
        if host.hasSuffix(".") { host.removeLast() }
        guard host.utf8.count <= 253,
              !host.hasPrefix("."),
              !host.hasPrefix("-"),
              !host.contains(".."),
              host.allSatisfy({ hostCharacters.contains($0) }) else { return nil }
        return host
    }
}

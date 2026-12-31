//
//  AppleScriptCommands+Parameters.swift
//  ImageGallery
//
//  Shared directParameter parsing for the AppleScript command family so each
//  command only decides its own error code and message.
//

import AppKit
import Foundation

nonisolated enum AppleScriptParameters {
    enum Text {
        case missing
        case value(String)
        case wrongType(String)
    }

    /// Accepts a direct string or an Apple event descriptor carrying text.
    static func text(_ parameter: Any?) -> Text {
        guard let parameter else { return .missing }
        if let string = parameter as? String {
            return .value(string)
        }
        if let descriptor = parameter as? NSAppleEventDescriptor {
            return .value(descriptor.stringValue ?? "")
        }
        return .wrongType(String(describing: type(of: parameter)))
    }

    /// Accepts a file URL, a POSIX path, or an Apple event list of paths.
    static func fileURLs(_ parameter: Any?) -> [URL] {
        guard let parameter else { return [] }
        if let url = parameter as? URL {
            return [url]
        }
        if let path = parameter as? String {
            return [URL(fileURLWithPath: path)]
        }
        if let descriptor = parameter as? NSAppleEventDescriptor {
            return descriptor.coerce(toDescriptorType: typeAEList).flatMap { list in
                (0..<list.numberOfItems).compactMap { index in
                    list.atIndex(index + 1)?.stringValue.flatMap { URL(fileURLWithPath: $0) }
                }
            } ?? []
        }
        return []
    }

    static func firstMissingFile(in urls: [URL]) -> URL? {
        urls.first { !FileManager.default.fileExists(atPath: $0.path) }
    }
}

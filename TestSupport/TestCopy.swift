//
//  TestCopy.swift
//  ImageGallery
//
//  Resolves expected user-facing copy for both test targets. UI tests run in a
//  separate process from the app, so they cannot read the app's compiled
//  Localizable.strings; TestSupport/TestLocalizations.json mirrors
//  Localizable.xcstrings and is refreshed by scripts/export-test-strings.py.
//  Expectations call `TestCopy.string("key")` or `TestCopy.format("key", ...)`
//  so the same assertion follows the active test language.
//

import Foundation

enum TestLanguage: String, CaseIterable, Sendable {
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case en

    /// AppleLanguages launch argument value used by UI tests.
    var appleLanguagesArgument: String { "(\(rawValue))" }

    /// AppleLocale launch argument value matching this language.
    var appleLocale: String {
        switch self {
        case .zhHans: return "zh_CN"
        case .zhHant: return "zh_TW"
        case .en: return "en_US"
        }
    }

    var locale: Locale { Locale(identifier: appleLocale) }

    /// The language under test. `IG_TEST_LANGUAGE` overrides the pinned
    /// Simplified Chinese default; a test plan running another language should
    /// set both its language and this environment variable so the launched app
    /// and `TestCopy` expectations agree.
    static var active: TestLanguage {
        guard let raw = ProcessInfo.processInfo.environment["IG_TEST_LANGUAGE"] else {
            return .zhHans
        }
        switch raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "zh-hans", "zh_cn", "zh-cn", "zh":
            return .zhHans
        case "zh-hant", "zh_tw", "zh-tw", "zh_hk", "zh-hk":
            return .zhHant
        case "en", "en-us", "en_us":
            return .en
        default:
            return .zhHans
        }
    }
}

/// Localized expectation lookup backed by the generated test string catalogue.
enum TestCopy {
    static var language: TestLanguage { TestLanguage.active }

    /// Localized value for `key` in the active test language.
    static func string(_ key: String) -> String {
        string(key, language: language)
    }

    /// Localized value for `key` in an explicit language (used by contracts).
    static func string(_ key: String, language: TestLanguage) -> String {
        guard let value = catalog[key]?[language.rawValue], !value.isEmpty else {
            preconditionFailure("TestCopy: missing '\(key)' for \(language.rawValue)")
        }
        return value
    }

    /// Localized template for `key` formatted with the active language's
    /// locale, matching `String.localizedStringWithFormat` call sites.
    static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: string(key), locale: language.locale, arguments: arguments)
    }

    /// Localized template formatted in an explicit language.
    static func format(_ key: String, language: TestLanguage, _ arguments: CVarArg...) -> String {
        String(format: string(key, language: language), locale: language.locale, arguments: arguments)
    }

    private struct Catalogue: Decodable, Sendable {
        let strings: [String: [String: String]]
    }

    private static let catalog: [String: [String: String]] = {
        let bundle = Bundle(for: TestCopyBundleToken.self)
        guard let url = bundle.url(forResource: "TestLocalizations", withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let catalogue = try? JSONDecoder().decode(Catalogue.self, from: data)
        else {
            preconditionFailure("TestCopy: TestLocalizations.json missing from \(bundle.bundlePath)")
        }
        return catalogue.strings
    }()
}

private final class TestCopyBundleToken {}

//
//  UserDefault.swift
//  ImageGallery
//
//  UserDefaults property wrappers retained for a future non-observable owner.
//  No production type uses these wrappers today.
//  UserSettings currently uses stored properties with didSet so Observation can
//  track changes directly. Keep this API isolated until a separate
//  compatibility decision either gives it a real owner or removes it.
//

import Foundation

/// UserDefaults-backed property wrapper for non-optional values.
///
/// Usage:
/// ```
/// @UserDefault("keyName", default: 42)
/// var someValue: Int
/// ```
///
/// Behavior:
/// - `wrappedValue` get: returns `defaultValue` when the key is missing or the type mismatches (same as the field's declared default)
/// - `wrappedValue` set: persists to UserDefaults automatically
/// - `defaults` parameter: .standard by default; tests pass an isolated suite
///
/// Applicable to:
/// - String/Int/Double/Bool: use T directly
/// - String?/Data? etc.: use OptionalUserDefault
@propertyWrapper
struct UserDefault<Value>: Sendable {
    let key: String
    let defaultValue: Value
    var defaults: UserDefaults

    init(_ key: String, default defaultValue: Value, defaults: UserDefaults = .standard) {
        self.key = key
        self.defaultValue = defaultValue
        self.defaults = defaults
    }

    var wrappedValue: Value {
        get {
            // Missing key falls back to defaultValue; type mismatch also falls back to defaultValue (defensive)
            if let value = defaults.object(forKey: key) as? Value {
                return value
            }
            return defaultValue
        }
        set {
            defaults.set(newValue, forKey: key)
        }
    }
}

/// UserDefaults-backed property wrapper for optional values.
///
/// Behavior:
/// - Missing key returns nil
/// - Setting nil: removeObject (equivalent to the old didSet defaults.set(nil) — UserDefaults removes the key either way)
/// - Setting non-nil: defaults.set
///
/// Applicable to:
/// - String?/Data?: use T = String/Data directly
@propertyWrapper
struct OptionalUserDefault<Value>: Sendable {
    let key: String
    var defaults: UserDefaults

    init(_ key: String, defaults: UserDefaults = .standard) {
        self.key = key
        self.defaults = defaults
    }

    var wrappedValue: Value? {
        get {
            if let value = defaults.object(forKey: key) as? Value {
                return value
            }
            return nil
        }
        set {
            if let value = newValue {
                defaults.set(value, forKey: key)
            } else {
                defaults.removeObject(forKey: key)
            }
        }
    }
}

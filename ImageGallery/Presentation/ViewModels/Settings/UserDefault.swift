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
/// 用法:
/// ```
/// @UserDefault("keyName", default: 42)
/// var someValue: Int
/// ```
///
/// 行为:
/// - `wrappedValue` get: 缺 key 或类型不匹配时返回 `defaultValue` (跟 field 声明默认值等价)
/// - `wrappedValue` set: 自动 UserDefaults 持久化
/// - `defaults` 参数: 默认 .standard; 测试传 isolated suite
///
/// 适用:
/// - String/Int/Double/Bool: T 直接用
/// - String?/Data? 等: 用 OptionalUserDefault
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
            // 缺 key 走 defaultValue; 类型不匹配也走 defaultValue (防御)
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
/// 行为:
/// - 缺 key 返回 nil
/// - 设 nil: removeObject (跟旧 didSet defaults.set(nil) 等价 — UserDefaults 都会 remove key)
/// - 设非 nil: defaults.set
///
/// 适用:
/// - String?/Data?: T = String/Data 直接用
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

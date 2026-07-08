//
//  UserDefault.swift
//  ImageGallery
//
//  V6.404 (P1-1 Settings.swift 拆分): @UserDefault property wrapper
//    解决 (V6.404 时期):
//      - 35 个 didSet { defaults.set(_, forKey: ...) } boilerplate
//      - 35 段 init reader (if defaults.object(forKey:) != nil { ... } 模式)
//      - Settings.swift 388 行 → 收口
//
//  V6.405.1 (bug fix, 2026-07-05): 暂不实际使用
//    Swift 6.3 工具链下 @Observable 宏 (ObservationTracked) 严格化:
//    在已挂 property wrapper 的属性 (如 @UserDefault var x: T) 上, 还会试图再生成
//    @storageRestrictions(initializes: _x) 的 storage, 跟 wrapper 的 _x 存储重名, 编译失败:
//      "Property wrapper cannot be applied to a computed property"
//    临时回滚: UserSettings 改用 didSet 模式 (V5.58-1 范式, 跟 V6.404 前等价行为)。
//    本文件 wrapper 定义保留, 头注释记录问题根因, 等待以下任一方案:
//      1) Apple 修复 @ObservationTracked 跟 @UserDefault-like wrapper 兼容性
//      2) wrapper 加 @storageRestrictions + init(initialValue:) 显式标注 (Swift 6.3 范式)
//      3) 项目改用 V6.12 isolated suite + didSet 模式 (当前方案)
//    待任一方案落地后, 本 wrapper 可重新启用, 改回 Settings.swift 收口。
//
//  设计意图 (历史):
//    - UserDefault<T>: T 是 String/Int/Double/Bool 等非可选值, 缺 key 走 defaultValue
//    - OptionalUserDefault<T>: T 是 String?/Data? 等可选值, 缺 key 走 nil
//    - 2 个 wrapper 全部走 defaults.set/get, UserSettings 只声明 @UserDefault("key", default: T) var x: T
//
//  兼容性 (历史):
//    - V6.12 收尾 ②: UserDefaults 实例注入 (测试 isolated suite)
//      wrapper init 接受 defaults 参数, 默认 .standard
//    - V5.58-1: 加 init() 从 UserDefaults 读 — 修 V5.52-2 漏的 init-from-UserDefaults
//      wrapper 内部 get/set 自动走 UserDefaults, 外部 0 感知
//

import Foundation

/// V6.404: @UserDefault property wrapper — 消除 Settings.swift 35 字段 didSet + init reader boilerplate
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
/// 适用 (V6.404):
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

/// V6.404: @OptionalUserDefault — String?/Data? 等可选字段专用
///
/// 行为:
/// - 缺 key 返回 nil
/// - 设 nil: removeObject (跟旧 didSet defaults.set(nil) 等价 — UserDefaults 都会 remove key)
/// - 设非 nil: defaults.set
///
/// 适用 (V6.404):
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

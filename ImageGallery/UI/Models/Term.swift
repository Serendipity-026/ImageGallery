//
//  Term.swift
//  ImageGallery
//
//  Terminology dictionary for user-visible product terms.
//
//  术语选择:
//    - "图库" (不用 "图馆")
//    - "回收站" (不用 "垃圾箱")
//    - "图片" (不用 "照片"——跟系统 Photos.app 区分)
//
//  使用原则:
//    1. **专有名词进字典**——"图库/回收站/图片/照片" 等术语
//    2. **量词进字典**——"张" / "天" / "MB" 等
//    3. **格式进 Copy**——数字 + 量词组合 ("N 张", "N 天")——Copy 字典管
//    4. **DisplayName 走 enum 自身**——ViewMode.displayName / ThumbnailLayoutMode.displayName 已自带
//
//  不动:
//    - swift identifier (枚举 case / func 名 / 变量名)——Term 只管用户可见字符串
//    - URL path / UserDefaults key——跟 i18n 无关
//    - 注释里的术语——Term 字典没法控制注释
//

import Foundation

/// 术语字典: 所有用户可见专有名词的统一来源。
///
/// 引用方式:
/// ```swift
/// Text("Hello \(Term.library)")      // 不用 Text("Hello 图库")
/// ```
enum Term {
    // MARK: - 专有名词

    // 走 xcstrings String Catalog，调用方保持 Term.xxx API。

    /// "图库"——不用 "图馆"。
    static var library: String { String(localized: "termLibrary", defaultValue: "图库") }

    /// "图片"——不用 "照片" (跟系统 Photos.app 区分, 减少概念混淆)
    static var photo: String { String(localized: "termPhoto", defaultValue: "图片") }

    /// "回收站"——不用 "垃圾箱"。
    static var recycleBin: String { String(localized: "termRecycleBin", defaultValue: "回收站") }

    // MARK: - 量词

}

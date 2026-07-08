//
//  CrashReporter.swift
//  ImageGallery
//
//  V6.64.2 (可用性 + UX): 崩溃日志捕获
//
//  设计:
//  - 监听 uncaught exception + POSIX 信号 (SIGSEGV / SIGABRT / SIGBUS / SIGFPE / SIGILL / SIGTRAP)
//  - 写 ~/Library/Logs/ImageGallery/crash-<timestamp>.log
//  - log 内容: 异常名 + reason + call stack + 系统版本 + app version
//  - 不发邮件 (隐私), 让用户主动 Help 菜单 "在 Finder 中显示崩溃日志" 附给 bug report
//
//  Photos 真版行为: macOS Sonoma+ Photos.app 有匿名 crash report (NSUserNotification),
//    ImageGallery 没接入 Crashlytics / Sentry — 不传任何用户数据, 本地 log 让用户决定
//
//  Swift 实现注意:
//  - NSSetUncaughtExceptionHandler / signal() 都接 C function pointer (@convention(c))
//  - Swift closure 不能 capture context (报错 "C function pointer cannot be formed from closure")
//  - 用全局 @_cdecl 函数 + 全局静态变量传递信息
//
//  V6.405.2 (bug fix, 2026-07-05): Swift 6 mode @_cdecl 函数不能直接传给 Darwin.signal /
//    NSSetUncaughtExceptionHandler — 报 "A C function pointer can only be formed from a
//    reference to a 'func' or a literal closure" (Swift 6.3 严格并发)
//    修法: 显式声明 `@convention(c) (Int32) -> Void` / `@convention(c) (NSException) -> Void`
//    局部常量接 @_cdecl 函数引用, 再传给 API
//    行为零变化: @_cdecl 本身已是 C calling convention, cast 仅为类型匹配
//  V6.406 (bug fix, 2026-07-05): V6.405.2 修法在 Xcode 26.6 仍报同样错 — 中间 let 被推导成
//    普通 closure type, 失去 @_cdecl 身份, 调用点拿到的不是 C function pointer
//    修法: 取消中间 let, 直接 Darwin.signal(SIGSEGV, handleSignal) — 调用点 Swift 编译器
//    能识别 @_cdecl 函数引用, 隐式按 C calling convention 转换
//    行为零变化, 11 行删, 错误消失
//  V6.407 (bug fix, 2026-07-05): V6.406 修法在 Xcode 26.6 仍报 — Swift 6.3 strict concurrency
//    把 @_cdecl 函数引用视作 "C function reference" 而非 plain 'func', 拒收
//    修法: literal closure 包装 { handleSignal($0) } — 满足 "literal closure" 分支
//    行为零变化, closure body 立即调 @_cdecl 函数, 0 capture, 0 性能开销
//

import Foundation
import AppKit
import os.log

// MARK: - V6.64.2: 全局 @_cdecl handler + 全局变量传递
//
//  Swift @_cdecl 函数不能放 enum 内 (enum 是 value type), 放 file-level.
//  全局变量是 process 唯一的, 多次 install() 会覆盖 (设计意图: idempotent 防重挂)

private var crashType: String = ""
private var crashName: String = ""
private var crashReason: String = ""
private var crashStack: String = ""
private var crashReporterInstalledInProcess = false

/// V6.64.2: C 兼容的 uncaught exception handler — @_cdecl 函数名固定
@_cdecl("imageGalleryUncaughtExceptionHandler")
private func handleUncaughtException(_ exception: NSException) {
    crashType = "UncaughtException"
    crashName = exception.name.rawValue
    crashReason = exception.reason ?? ""
    crashStack = exception.callStackSymbols.joined(separator: "\n")
    CrashReporter.writeCrashLogFile()
}

/// V6.64.2: C 兼容的 signal handler
@_cdecl("imageGallerySignalHandler")
private func handleSignal(_ sig: Int32) {
    crashType = "Signal"
    // 通过 sig 反推名字 (SIGSEGV / SIGABRT 等)
    crashName = signalName(sig)
    crashReason = "Signal \(sig) received"
    crashStack = Thread.callStackSymbols.joined(separator: "\n")
    CrashReporter.writeCrashLogFile()
    // 调 SIG_DFL 让系统正常处理 (terminate + 产生 core dump 供 Xcode 查看)
    Darwin.signal(sig, SIG_DFL)
    raise(sig)
}

/// V6.64.2: sig → 名字
private func signalName(_ sig: Int32) -> String {
    switch sig {
    case SIGSEGV: return "SIGSEGV"
    case SIGABRT: return "SIGABRT"
    case SIGBUS:  return "SIGBUS"
    case SIGFPE:  return "SIGFPE"
    case SIGILL:  return "SIGILL"
    case SIGTRAP: return "SIGTRAP"
    default:      return "SIG\(sig)"
    }
}

// MARK: - V6.64.2: CrashReporter enum (公开 API)

enum CrashReporter {
    /// V6.64.2: 启动 crash reporter (调一次即可, 通常在 AppDelegate.applicationDidFinishLaunching)
    /// - 安全 idempotent: 多次调用不会重复挂 handler (process-local 标记)
    static func install() {
        guard crashReporterInstalledInProcess == false else { return }
        crashReporterInstalledInProcess = true

        // 1. uncaught exception handler
        // Swift 6 严格并发: NSSetUncaughtExceptionHandler 接 NSUncaughtExceptionHandler*
        //   (= @convention(c) (NSException) -> Void)
        // V6.405.2 修法: 中间 let exceptionHandler (@convention(c) typed)
        // V6.406 (bug fix, 2026-07-05): Xcode 26.6 / Swift 6.3 仍然拒收 "let 存 @_cdecl ref 再传 C API"
        //   报 "A C function pointer can only be formed from a reference to a 'func' or a literal
        //   closure" — 中间 let 被推导成 closure type, 失去 @_cdecl 身份
        //   修法: 直接传 @_cdecl 函数引用, 调用点 Swift 编译器能识别 @_cdecl 仍按 C 约定
        //   行为零变化: @_cdecl 自身 C calling convention, 不需要中间类型 cast
        // V6.407 (bug fix, 2026-07-05): V6.406 "直接传 @_cdecl 引用" 仍被 Xcode 26.6 拒收
        //   @_cdecl 函数虽然是 C calling convention, 但 Swift 6.3 strict concurrency 把 @_cdecl
        //   函数引用视作 "C function reference", 不是 plain Swift 'func' — "C function pointer
        //   can only be formed from a reference to a 'func' or a literal closure" 第二个选项
        //   才是 V6.407 用的 literal closure
        //   修法: 套 literal closure { handleUncaughtException($0) } — Swift 编译器把 literal
        //   closure 隐式转 C function pointer (@convention(c) 自动推断)
        //   行为零变化: closure 立即调 @_cdecl 函数, 0 capture
        NSSetUncaughtExceptionHandler({ handleUncaughtException($0) })

        // 2. POSIX signal handler
        //   跟 exception handler 同根问题 (V6.407), literal closure 包装 @_cdecl ref
        //   0 capture list: closure body 立即调 handleSignal, 跟直接传 @_cdecl 等价
        Darwin.signal(SIGSEGV, { handleSignal($0) })
        Darwin.signal(SIGABRT, { handleSignal($0) })
        Darwin.signal(SIGBUS, { handleSignal($0) })
        Darwin.signal(SIGFPE, { handleSignal($0) })
        Darwin.signal(SIGILL, { handleSignal($0) })
        Darwin.signal(SIGTRAP, { handleSignal($0) })

        os_log("CrashReporter installed", log: .default, type: .info)
    }

    /// V6.64.2: 写 crash log 文件 + os_log — 由全局 @_cdecl handler 调用
    ///   - 文件路径: ~/Library/Logs/ImageGallery/crash-<unix-timestamp>.log
    ///   - 内容: 类型 + 名称 + reason + call stack + 系统版本 + app 版本
    static func writeCrashLogFile() {
        let timestamp = Int(Date().timeIntervalSince1970)
        // V6.188.2: 抽 static let cache (跟 DateFormatters enum 范式一致, ISO8601 极低频但统一管理)
        let iso = DateFormatters.iso8601.string(from: Date())

        let systemVersion = ProcessInfo.processInfo.operatingSystemVersionString
        let appVersion = AppVersion.current.shortString

        let body = """
        ============================
        ImageGallery Crash Report
        ============================
        Time:     \(iso) (unix \(timestamp))
        Type:     \(crashType)
        Name:     \(crashName)
        Reason:   \(crashReason.isEmpty ? "(none)" : crashReason)
        macOS:    \(systemVersion)
        App:      ImageGallery \(appVersion)

        --- Call stack ---
        \(crashStack)

        --- End of report ---
        """

        let logsDir = logDirectory()
        try? FileManager.default.createDirectory(at: logsDir, withIntermediateDirectories: true)
        let logFile = logsDir.appendingPathComponent("crash-\(timestamp).log")
        try? body.write(to: logFile, atomically: true, encoding: .utf8)

        // 也写 os_log 供 Console.app
        os_log("Crash: %{public}@", log: .default, type: .fault, body)
    }

    /// V6.64.2: ~/Library/Logs/ImageGallery/ 目录
    static func logDirectory() -> URL {
        let home = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return home.appendingPathComponent("Logs/ImageGallery", isDirectory: true)
    }

    /// V6.64.2: 在 Finder 打开 log 目录 — Help 菜单 "在 Finder 中显示崩溃日志" 调用
    @MainActor
    static func revealLogsInFinder() {
        let dir = logDirectory()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        NSWorkspace.shared.activateFileViewerSelecting([dir])
    }
}

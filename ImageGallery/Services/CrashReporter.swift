//
//  CrashReporter.swift
//  ImageGallery
//
//  Local crash log capture.
//  Installs uncaught exception and POSIX signal handlers, writes crash reports
//  to ~/Library/Logs/ImageGallery, and leaves sharing to the user.
//
//  Swift note: the C APIs require @convention(c) pointers. The literal
//  closures below call file-level @_cdecl handlers without capturing context.
//

import Foundation
import AppKit
import os.log

// MARK: - C-compatible handlers

private var crashType: String = ""
private var crashName: String = ""
private var crashReason: String = ""
private var crashStack: String = ""
private var crashReporterInstalledInProcess = false

/// C-compatible uncaught exception handler.
@_cdecl("imageGalleryUncaughtExceptionHandler")
private func handleUncaughtException(_ exception: NSException) {
    crashType = "UncaughtException"
    crashName = exception.name.rawValue
    crashReason = exception.reason ?? ""
    crashStack = exception.callStackSymbols.joined(separator: "\n")
    CrashReporter.writeCrashLogFile()
}

/// C-compatible POSIX signal handler.
@_cdecl("imageGallerySignalHandler")
private func handleSignal(_ sig: Int32) {
    crashType = "Signal"
    // Convert signal numbers to readable names.
    crashName = signalName(sig)
    crashReason = "Signal \(sig) received"
    crashStack = Thread.callStackSymbols.joined(separator: "\n")
    CrashReporter.writeCrashLogFile()
    // Restore default handling so the process terminates normally.
    Darwin.signal(sig, SIG_DFL)
    raise(sig)
}

/// Converts a POSIX signal to a readable name.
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

// MARK: - Public API

enum CrashReporter {
    /// Installs crash handlers once per process.
    static func install() {
        guard crashReporterInstalledInProcess == false else { return }
        crashReporterInstalledInProcess = true

        // Literal closures satisfy the C function pointer requirement without captures.
        NSSetUncaughtExceptionHandler({ handleUncaughtException($0) })

        // Wrap the @_cdecl function in literal closures for Swift's C pointer rules.
        Darwin.signal(SIGSEGV, { handleSignal($0) })
        Darwin.signal(SIGABRT, { handleSignal($0) })
        Darwin.signal(SIGBUS, { handleSignal($0) })
        Darwin.signal(SIGFPE, { handleSignal($0) })
        Darwin.signal(SIGILL, { handleSignal($0) })
        Darwin.signal(SIGTRAP, { handleSignal($0) })

        os_log("CrashReporter installed", log: .default, type: .info)
    }

    /// Writes a local crash log file and mirrors the report to Console.app.
    static func writeCrashLogFile() {
        let timestamp = Int(Date().timeIntervalSince1970)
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

        // Mirror to Console.app.
        os_log("Crash: %{public}@", log: .default, type: .fault, body)
    }

    /// Crash log directory.
    static func logDirectory() -> URL {
        let home = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return home.appendingPathComponent("Logs/ImageGallery", isDirectory: true)
    }

    /// Reveals the crash log directory in Finder.
    @MainActor
    static func revealLogsInFinder() {
        let dir = logDirectory()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        NSWorkspace.shared.activateFileViewerSelecting([dir])
    }
}

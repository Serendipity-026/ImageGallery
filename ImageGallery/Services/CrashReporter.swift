//
//  CrashReporter.swift
//  ImageGallery
//
//  Local crash log capture.
//  Records uncaught Objective-C exceptions locally. Fatal POSIX signals are
//  deliberately left to macOS crash reporting because Foundation, Swift
//  allocation, and file I/O are not async-signal-safe.
//

import AppKit
import Foundation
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

// MARK: - Public API

enum CrashReporter {
    /// Installs crash handlers once per process.
    static func install() {
        guard crashReporterInstalledInProcess == false else { return }
        crashReporterInstalledInProcess = true

        NSSetUncaughtExceptionHandler({ handleUncaughtException($0) })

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
        let home =
            FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first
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

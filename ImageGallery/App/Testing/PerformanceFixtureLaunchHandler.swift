import Foundation
import SwiftData
import os

enum PerformanceFixtureLaunchHandler {
    static func runAndExit(
        request: (action: String, count: Int, seed: UInt64),
        modelContainer: ModelContainer
    ) -> Never {
        guard let root = AppRuntimeEnvironment.storageRoot() else {
            Logger.app.critical("拒绝生成性能 fixture：隔离目录无效")
            Darwin.exit(EXIT_FAILURE)
        }
        do {
            let configuration = try LargeLibraryFixtureConfiguration(
                photoCount: request.count,
                seed: request.seed,
                includesExpiredTrash: !ProcessInfo.processInfo.arguments.contains("-performance-active-only"),
                mixedMedia: ProcessInfo.processInfo.arguments.contains("-performance-mixed-media")
            )
            let manifest: LargeLibraryFixtureManifest
            if request.action == "prepare" {
                manifest = try LargeLibraryFixtureBuilder.build(
                    configuration: configuration,
                    root: root,
                    modelContainer: modelContainer
                )
            } else {
                manifest = try LargeLibraryFixtureBuilder.verify(
                    configuration: configuration,
                    root: root,
                    modelContainer: modelContainer
                )
            }
            Logger.app.info(
                "性能 fixture 操作完成: action=\(request.action, privacy: .public) profile=\(manifest.profileID, privacy: .public) photos=\(manifest.photoCount, privacy: .public) digest=\(manifest.logicalDigest, privacy: .public)"
            )
            if request.action == "verify" {
                let verificationURL = root.appendingPathComponent("verification.json")
                let payload = Data(
                    "{\"verified\":true,\"profileID\":\"\(manifest.profileID)\",\"logicalDigest\":\"\(manifest.logicalDigest)\"}\n".utf8
                )
                try payload.write(to: verificationURL, options: .atomic)
            }
            Darwin.exit(EXIT_SUCCESS)
        } catch {
            Logger.app.critical(
                "性能 fixture 生成失败: \(error.localizedDescription, privacy: .private)"
            )
            Darwin.exit(EXIT_FAILURE)
        }
    }
}

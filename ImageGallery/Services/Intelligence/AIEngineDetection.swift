//
//  AIEngineDetection.swift
//  ImageGallery
//
//  Detects installed AI engines and reports whether each can accept image input.
//

import AppKit
import Vision

nonisolated enum AIEngine: String, CaseIterable, Sendable {
    case vision, codex, deepSeek, workBuddy

    var bundleID: String? {
        switch self {
        case .vision: nil
        case .codex: "com.openai.codex"
        case .deepSeek: "com.deepseek.dsh"
        case .workBuddy: "com.tencent.workbuddy.mac"
        }
    }
}

nonisolated enum AIEngineStatus: Equatable, Sendable {
    case localReady, detected, missing, denied, timedOut, unavailable

    enum Access { case verified, unknown, denied }
    enum Location { case device, unknown }

    var location: Location { self == .localReady ? .device : .unknown }
    var authorization: Access {
        switch self {
        case .localReady: .verified
        case .denied: .denied
        default: .unknown
        }
    }
    // Discovery alone never grants an adapter permission to handle images.
    var imageInput: Access { self == .localReady ? .verified : .unknown }
    var canAnalyze: Bool { self == .localReady }
}

nonisolated struct AIEngineDetection: Sendable {
    var localCheck: @Sendable () async throws -> Bool = { try await checkVision() }
    var installed: @Sendable (String) throws -> Bool = {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil
    }
    var timeout: Duration = .seconds(8)

    // A synchronous Launch Services query may outlive cancellation. Stop waiting
    // at the deadline and discard late results without blocking the settings UI.
    func status(for engine: AIEngine) async -> AIEngineStatus {
        let stream = AsyncStream<AIEngineStatus> { continuation in
            let probe = Task.detached(priority: .utility) {
                do {
                    try Task.checkCancellation()
                    if let id = engine.bundleID {
                        continuation.yield(try installed(id) ? .detected : .missing)
                    } else {
                        continuation.yield(try await localCheck() ? .localReady : .unavailable)
                    }
                } catch CocoaError.fileReadNoPermission {
                    continuation.yield(.denied)
                } catch {
                    continuation.yield(.unavailable)
                }
                continuation.finish()
            }
            let timer = Task {
                try await Task.sleep(for: timeout)
                continuation.yield(.timedOut)
                continuation.finish()
            }
            continuation.onTermination = { _ in
                probe.cancel()
                timer.cancel()
            }
        }
        for await result in stream { return result }
        return .unavailable
    }

    private static func checkVision() async throws -> Bool {
        guard
            let canvas = CGContext(
                data: nil, width: 256, height: 256, bitsPerComponent: 8,
                bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { return false }
        canvas.setFillColor(gray: 1, alpha: 1)
        canvas.fillEllipse(in: CGRect(x: 64, y: 64, width: 128, height: 128))
        guard let image = canvas.makeImage() else { return false }
        let features = try await GenerateImageFeaturePrintRequest().perform(on: image)
        try Task.checkCancellation()
        let result = try await CalculateImageAestheticsScoresRequest().perform(on: image)
        return features.elementCount > 0 && result.overallScore.isFinite
    }
}

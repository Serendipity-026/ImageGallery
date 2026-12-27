import Foundation
import Testing
@testable import ImageGallery

struct AIEngineDetectionTests {
    @Test func standalone() async {
        let detector = AIEngineDetection(localCheck: { true }, installed: { _ in false })
        let local = await detector.status(for: .vision)
        #expect(local.canAnalyze)
        #expect(local.location == .device)
        #expect(local.imageInput == .verified)
        for engine in AIEngine.allCases where engine != .vision {
            #expect(await detector.status(for: engine) == .missing)
        }
    }

    @Test func discoveryIsNotAuthorization() async {
        let detector = AIEngineDetection(localCheck: { false }, installed: { $0 == "com.openai.codex" })
        #expect(await detector.status(for: .vision) == .unavailable)
        let status = await detector.status(for: .codex)
        #expect(status == .detected)
        #expect(!status.canAnalyze)
        #expect(status.authorization == .unknown)
        #expect(status.location == .unknown)
        #expect(status.imageInput == .unknown)
        #expect(await detector.status(for: .deepSeek) == .missing)
    }

    @Test func denialAndTimeout() async {
        let detector = AIEngineDetection(localCheck: {
            try await Task.sleep(for: .seconds(3))
            return true
        }, installed: { _ in throw CocoaError(.fileReadNoPermission) }, timeout: .milliseconds(100))
        #expect(await detector.status(for: .vision) == .timedOut)
        #expect(await detector.status(for: .workBuddy) == .denied)
        #expect(!AIEngineStatus.timedOut.canAnalyze)
    }
}

import AppKit
import Vision
import ImageIO

// Synthetic shapes are generated in memory.
func fixture(_ variant: Int) -> CGImage {
    let c = CGContext(data: nil, width: 256, height: 256, bitsPerComponent: 8, bytesPerRow: 0,
                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    c.setFillColor(red: 0.1, green: 0.3, blue: 0.6, alpha: 1)
    c.fill(CGRect(x: 0, y: 0, width: 256, height: 256))
    c.setFillColor(red: 1, green: 0.8, blue: 0.2, alpha: 1)
    if variant == 2 {
        for x in stride(from: 0, to: 256, by: 24) {
            c.fill(CGRect(x: x, y: 0, width: 12, height: 256))
        }
    } else {
        c.fillEllipse(in: CGRect(x: 64 + variant * 4, y: 64, width: 128, height: 128))
    }
    return c.makeImage()!
}

func analyze(_ image: CGImage) async throws -> (FeaturePrintObservation, Float) {
    let fingerprint = try await GenerateImageFeaturePrintRequest().perform(on: image)
    let score = try await CalculateImageAestheticsScoresRequest().perform(on: image).overallScore
    guard score.isFinite else { throw ProbeError.invalidScore }
    return (fingerprint, score)
}

enum ProbeError: Error { case invalidScore, invalidOrder, invalidFixture }

// Compare different preview resolutions of the same bundled test fixture.
func preview(_ size: Int) throws -> CGImage {
    let options: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceThumbnailMaxPixelSize: size,
        kCGImageSourceCreateThumbnailWithTransform: true
    ]
    guard let url = Bundle.main.url(forResource: "apollo", withExtension: "jpg"),
          let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    else { throw ProbeError.invalidFixture }
    return image
}

@MainActor
func foregroundSample() throws {
    var times = [Double]()
    for _ in 0..<120 {
        let start = ProcessInfo.processInfo.systemUptime
        _ = try autoreleasepool { try preview(256) }
        times.append((ProcessInfo.processInfo.systemUptime - start) * 1000)
    }
    times.sort()
    print("preview ms median=\(times[60]) p95=\(times[113])")
}

func checkPreviewImpact() async throws {
    for size in [625, 256, 64] {
        let (_, score) = try await analyze(preview(size))
        print("apollo size=\(size) aesthetics=\(score)")
    }
    try await foregroundSample()
    let image = try preview(256)
    let worker = Task.detached(priority: .utility) {
        while !Task.isCancelled { _ = try await analyze(image) }
    }
    defer { worker.cancel() }
    try await Task.sleep(for: .milliseconds(100))
    try await foregroundSample()
    worker.cancel()
    do {
        try await worker.value
    } catch VisionError.requestCancelled where worker.isCancelled {
        print("Vision acknowledged cancellation")
    } catch is CancellationError where worker.isCancelled {
        print("Task acknowledged cancellation")
    }
}

func benchmark(_ count: Int) async throws {
    let images = (0...2).map(fixture)
    let reference = try await analyze(images[0])
    var distances = [Double]()
    for image in images {
        let (features, score) = try await analyze(image)
        let distance = try reference.0.distance(to: features)
        print("distance=\(distance) aesthetics=\(score)")
        distances.append(Double(distance))
    }
    guard distances.allSatisfy({ $0.isFinite && $0 >= 0 }),
          distances[0] <= distances[1], distances[1] < distances[2] else { throw ProbeError.invalidOrder }
    let start = ProcessInfo.processInfo.systemUptime
    for i in 1...count {
        _ = try await analyze(images[i % images.count])
        if [100, 1000, count].contains(i) {
            var usage = rusage()
            getrusage(RUSAGE_SELF, &usage)
            print("n=\(i) seconds=\(ProcessInfo.processInfo.systemUptime - start) maxRSSBytes=\(usage.ru_maxrss)")
        }
    }
}

// Explicit opt-in only. Never send a prompt, image or inherited credentials.
func checkVersion(_ path: String) throws {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: path)
    process.arguments = ["--version"]
    process.environment = ["PATH": "/opt/homebrew/bin:/usr/bin:/bin",
                           "HOME": NSTemporaryDirectory()]
    process.standardInput = FileHandle.nullDevice
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    try process.run()
    let deadline = ProcessInfo.processInfo.systemUptime + 5
    while process.isRunning && ProcessInfo.processInfo.systemUptime < deadline {
        Thread.sleep(forTimeInterval: 0.05)
    }
    if process.isRunning {
        process.terminate()
        print("version timeout")
    } else {
        print("version exit=\(process.terminationStatus) reason=\(process.terminationReason.rawValue)")
    }
}

@main
struct Probe {
    static func main() async {
        setlinebuf(stdout)
        let args = CommandLine.arguments
        guard (args.count == 2 || (args.count == 3 && args[2] == "--versions")), let count = Int(args[1]), [3, 100, 1000, 10000].contains(count) else { exit(64) }
        for id in ["com.openai.codex", "com.deepseek.dsh", "com.tencent.workbuddy.mac", "invalid.imagegallery.fixture"] {
            let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
            print("\(id) detected=\(url != nil)")
        }
        if args.count == 3 {
            for path in ["/opt/homebrew/bin/codex",
                         "/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex",
                         "/Applications/DeepSeek Harness.app/Contents/Resources/runtime/cli/bin/dsh"] {
                print("check=\(path)")
                do { try checkVersion(path) }
                catch { print("version failed: \(error as NSError)") }
            }
        }
        do {
            try await benchmark(count)
            try await checkPreviewImpact()
        } catch {
            print("Vision failed: \(error)")
            exit(1)
        }
    }
}

import AppKit
import Foundation

/// Entry point for the Chromium native messaging host.
///
/// The browser starts this tool for `runtime.sendNativeMessage` (one process
/// per message) or for a `runtime.connectNative` port (one process, many
/// messages), and speaks the length-prefixed stdio protocol handled by
/// `NativeMessageFraming`. Each accepted message is handed to the app through
/// the same `imagegallery://web-import` route the Safari extension uses; the app
/// still requires an explicit confirmation before downloading or writing.
///
/// Diagnostics go to stderr, which Chromium forwards to the browser console.

/// Bounds the work a single long-lived port can request from this process.
let maximumMessagesPerProcess = 256

func writeStandardError(_ message: String) {
    FileHandle.standardError.write(Data("ImageGalleryNativeHost: \(message)\n".utf8))
}

func writeResponse(_ outcome: WebImportMessageHandler.Outcome, opened: Bool?) -> Bool {
    do {
        let payload = try WebImportMessageHandler.responseData(for: outcome, opened: opened)
        FileHandle.standardOutput.write(try NativeMessageFraming.encodeFrame(payload))
        return true
    } catch {
        writeStandardError("response-encoding-failed")
        return false
    }
}

/// Reports a protocol violation as a normal rejection so the extension sees a
/// reason instead of a bare connection loss, then stops.
func abort(_ reason: String) -> Never {
    _ = writeResponse(WebImportMessageHandler.rejection(reason), opened: nil)
    writeStandardError(reason)
    exit(1)
}

var handled = 0
while handled < maximumMessagesPerProcess {
    let payload: Data?
    do {
        payload = try NativeMessageFraming.readFrame(from: .standardInput)
    } catch {
        abort("malformed-frame")
    }

    // End of stream is the browser closing the port; nothing left to answer.
    guard let payload else { break }
    handled += 1

    let outcome = WebImportMessageHandler.outcome(forJSON: payload)
    guard let destination = outcome.destination else {
        _ = writeResponse(outcome, opened: nil)
        continue
    }
    _ = writeResponse(outcome, opened: NSWorkspace.shared.open(destination))
}

exit(0)

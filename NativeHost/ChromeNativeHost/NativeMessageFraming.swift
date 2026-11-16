import Foundation

/// Chromium native-messaging wire format: a UTF-8 JSON payload preceded by an
/// unsigned 32-bit payload length.
///
/// The protocol calls for the length to be in the platform byte order. Every
/// Mac this ships on is little-endian, and this code reads and writes
/// little-endian bytes explicitly instead of aliasing host memory, so a wrong
/// assumption surfaces as a rejected frame rather than as a garbage length.
enum NativeMessageFraming {
    static let lengthPrefixSize = 4

    /// A frame carries at most two URLs plus a batch identifier. The inbound
    /// cap is far above that so the host never buffers arbitrary data on behalf
    /// of a misbehaving extension.
    static let maximumInboundLength = 64 * 1024
    static let maximumOutboundLength = 16 * 1024

    enum FramingError: Error {
        case invalidLength(UInt32)
        case truncatedFrame
        case oversizedResponse
    }

    /// Reads exactly `count` bytes. Returns nil when the stream ends first,
    /// which is how the browser closes a native messaging port.
    static func readExactly(_ count: Int, from handle: FileHandle) -> Data? {
        var buffer = Data()
        buffer.reserveCapacity(count)
        while buffer.count < count {
            let chunk = handle.readData(ofLength: count - buffer.count)
            if chunk.isEmpty { return nil }
            buffer.append(chunk)
        }
        return buffer
    }

    /// Returns nil at a clean end of stream and throws when the length prefix
    /// is out of range or the payload stops mid-frame.
    static func readFrame(from handle: FileHandle) throws -> Data? {
        guard let header = readExactly(lengthPrefixSize, from: handle) else { return nil }
        let bytes = [UInt8](header)
        let length = UInt32(bytes[0])
            | UInt32(bytes[1]) << 8
            | UInt32(bytes[2]) << 16
            | UInt32(bytes[3]) << 24
        guard length > 0, length <= UInt32(maximumInboundLength) else {
            throw FramingError.invalidLength(length)
        }
        guard let payload = readExactly(Int(length), from: handle) else {
            throw FramingError.truncatedFrame
        }
        return payload
    }

    static func encodeFrame(_ payload: Data) throws -> Data {
        guard payload.count <= maximumOutboundLength else { throw FramingError.oversizedResponse }
        var frame = Data(capacity: payload.count + lengthPrefixSize)
        let length = UInt32(payload.count)
        frame.append(contentsOf: [
            UInt8(truncatingIfNeeded: length),
            UInt8(truncatingIfNeeded: length >> 8),
            UInt8(truncatingIfNeeded: length >> 16),
            UInt8(truncatingIfNeeded: length >> 24)
        ])
        frame.append(payload)
        return frame
    }
}

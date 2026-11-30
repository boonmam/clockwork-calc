#if CLOCKWORK_X3_EXPANSION
// Ported from OpenLabel (MIT). See bundled OpenLabel.txt.
import Foundation

enum OrgbroX3Protocol {
    static let width = 864
    static func frame(_ command: UInt8, sequence: Int, payload: [UInt8]) -> Data {
        precondition(payload.count <= 65535)
        return Data([0x64, command, UInt8(sequence & 63), UInt8(payload.count & 255), UInt8(payload.count >> 8)] + payload + [0,0,0,0,0x9b])
    }
    static func job(raster: [UInt8], feed: Int = 200) -> Data {
        precondition(!raster.isEmpty && raster.count % 108 == 0)
        var data = frame(0x0a, sequence: 15, payload: [0x78])
        data.append(frame(0x09, sequence: 16, payload: [0x0c]))
        var sequence = 17
        for start in stride(from: 0, to: raster.count, by: 432) {
            var block = Array(raster[start..<min(start + 432, raster.count)])
            block += Array(repeating: 0, count: 432 - block.count)
            data.append(frame(0, sequence: sequence, payload: block)); sequence += 1
        }
        data.append(frame(2, sequence: sequence, payload: [UInt8(feed & 255), UInt8((feed >> 8) & 255)]))
        return data
    }
}

#endif

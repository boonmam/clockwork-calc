#if CLOCKWORK_X3_EXPANSION
import XCTest
import UIKit
@testable import ClockworkCalc

final class OrgbroX3Tests: XCTestCase {
    func testSmallTestPrintIsShortAndHasInk() throws {
        let raster = try OrgbroX3Raster.testPrint(paperWidth: 80)
        XCTAssertEqual(raster.height, 216)
        XCTAssertTrue(raster.bytes.contains { $0 != 0 })
        let job = [UInt8](OrgbroX3Protocol.job(raster: raster.bytes, feed: 200))
        XCTAssertLessThan(job.count, 25000)
        XCTAssertEqual(Array(job.suffix(7).prefix(2)), [200, 0])
    }
    func testFrameLengthAndSequenceWrap() {
        let bytes = [UInt8](OrgbroX3Protocol.frame(0, sequence: 65, payload: [UInt8](repeating: 0xaa, count: 432)))
        XCTAssertEqual(Array(bytes.prefix(5)), [0x64, 0, 1, 0xb0, 1])
        XCTAssertEqual(bytes.count, 442)
        XCTAssertEqual(Array(bytes.suffix(5)), [0,0,0,0,0x9b])
    }
    func testPartialRasterPadsToFourRowsAndFeeds() {
        let bytes = [UInt8](OrgbroX3Protocol.job(raster: [UInt8](repeating: 0x80, count: 108)))
        XCTAssertEqual(bytes.count, 11 + 11 + 442 + 12)
        XCTAssertEqual(Array(bytes[27..<135]), [UInt8](repeating: 0x80, count: 108))
        XCTAssertTrue(bytes[135..<459].allSatisfy { $0 == 0 })
        XCTAssertEqual(Array(bytes.suffix(12)), [0x64,2,18,2,0,200,0,0,0,0,0,0x9b])
    }
    func testRasterMatchesPreviewAndMargins() throws {
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        let source = UIGraphicsImageRenderer(size: CGSize(width: 100, height: 100), format: format).image { ctx in
            UIColor.white.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 100, height: 100))
            UIColor.black.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 100, height: 50))
        }
        for paper in [50, 80] {
            let raster = try OrgbroX3Raster.render(source, paperWidth: paper)
            XCTAssertEqual(raster.bytes.count, raster.height * 108)
            XCTAssertEqual(raster.image.size.width, 864)
            XCTAssertTrue(raster.bytes.prefix(18*108).allSatisfy { $0 == 0 })
            XCTAssertTrue(raster.bytes.suffix(18*108).allSatisfy { $0 == 0 })
            XCTAssertTrue(raster.bytes.contains(255))
            let cg = try XCTUnwrap(raster.image.cgImage)
            let provider = try XCTUnwrap(cg.dataProvider?.data)
            let pixels = try XCTUnwrap(CFDataGetBytePtr(provider))
            for y in stride(from: 0, to: raster.height, by: 13) {
                for x in 0..<864 {
                    let black = (raster.bytes[y*108+x/8] & (0x80 >> (x%8))) != 0
                    XCTAssertEqual(black, pixels[y*cg.bytesPerRow+x] == 0)
                }
            }
        }
        XCTAssertThrowsError(try OrgbroX3Raster.render(source, paperWidth: 60))
    }
}
#endif

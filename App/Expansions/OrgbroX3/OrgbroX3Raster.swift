#if CLOCKWORK_X3_EXPANSION
import UIKit

struct OrgbroX3Raster {
    let image: UIImage
    let bytes: [UInt8]
    let height: Int

    static func testPrint(paperWidth: Int) throws -> OrgbroX3Raster {
        let format = UIGraphicsImageRendererFormat(); format.scale = 1; format.opaque = true
        let source = UIGraphicsImageRenderer(size: CGSize(width: 828, height: 180), format: format).image { context in
            UIColor.white.setFill(); context.fill(CGRect(x: 0, y: 0, width: 828, height: 180))
            ("Clockwork Calc · X3 test" as NSString).draw(at: CGPoint(x: 12, y: 8), withAttributes: [
                .font: UIFont.systemFont(ofSize: 34, weight: .semibold), .foregroundColor: UIColor.black
            ])
            UIColor.black.setFill()
            context.fill(CGRect(x: 12, y: 64, width: 804, height: 3))
            for index in 0..<12 { context.fill(CGRect(x: 12 + index*67, y: 82, width: 32, height: 24)) }
        }
        return try render(source, paperWidth: paperWidth)
    }

    static func render(_ source: UIImage, paperWidth: Int) throws -> OrgbroX3Raster {
        guard [50, 80].contains(paperWidth), source.size.width > 0, source.size.height > 0 else {
            throw CalculationError(message: "Choose a 50 or 80 mm roll and a valid plot image.")
        }
        let width = OrgbroX3Protocol.width
        let contentWidth = Int(Double(width) * Double(paperWidth) / 80) - 36
        let contentHeight = Int((Double(contentWidth) * source.size.height / source.size.width).rounded(.up))
        guard contentHeight > 0, contentHeight <= 12000 else {
            throw CalculationError(message: "This plot is too long to print. Hide some equations and try again.")
        }
        let height = contentHeight + 36
        let format = UIGraphicsImageRendererFormat(); format.scale = 1; format.opaque = true
        let scaled = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { context in
            UIColor.white.setFill(); context.fill(CGRect(x: 0, y: 0, width: width, height: height))
            source.draw(in: CGRect(x: (width-contentWidth)/2, y: 18, width: contentWidth, height: contentHeight))
        }
        guard let cgImage = scaled.cgImage,
              let gray = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                   space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue),
              let pixels = gray.data?.assumingMemoryBound(to: UInt8.self) else {
            throw CalculationError(message: "Could not prepare the print raster.")
        }
        gray.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        var bytes = [UInt8](repeating: 0, count: height * (width/8))
        for y in 0..<height {
            for x in 0..<width {
                let black = pixels[y*width+x] < 200
                pixels[y*width+x] = black ? 0 : 255
                if black { bytes[y*(width/8)+x/8] |= 0x80 >> (x%8) }
            }
        }
        guard let preview = gray.makeImage() else { throw CalculationError(message: "Could not prepare the print preview.") }
        return OrgbroX3Raster(image: UIImage(cgImage: preview), bytes: bytes, height: height)
    }
}
#endif

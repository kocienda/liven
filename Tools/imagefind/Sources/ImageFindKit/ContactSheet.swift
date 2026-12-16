import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// The kept images tiled in a grid, each fitted to its cell with its number over its top-left corner, as one PNG a
/// session can read to choose.
public enum ContactSheet {
    public static func png(of pictures: [(number: Int, data: Data)], columns: Int = 5, cell: Int = 320) -> Data? {
        guard !pictures.isEmpty else { return nil }
        let cols = min(columns, pictures.count)
        let rows = (pictures.count + cols - 1) / cols
        let gap = 8
        let width = cols * cell + (cols + 1) * gap
        let height = rows * cell + (rows + 1) * gap
        guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.setFillColor(CGColor(gray: 0.15, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        ctx.interpolationQuality = .high
        for (i, p) in pictures.enumerated() {
            let col = i % cols, row = i / cols
            let x = gap + col * (cell + gap)
            let y = height - (gap + row * (cell + gap)) - cell
            let box = CGRect(x: x, y: y, width: cell, height: cell)
            if let image = thumbnail(p.data, size: cell) {
                let s = min(Double(cell) / Double(image.width), Double(cell) / Double(image.height))
                let w = Double(image.width) * s, h = Double(image.height) * s
                ctx.draw(image, in: CGRect(x: box.midX - w / 2, y: box.midY - h / 2, width: w, height: h))
            }
            label(String(p.number), in: ctx, at: CGPoint(x: box.minX, y: box.maxY))
        }
        guard let image = ctx.makeImage() else { return nil }
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, image, nil)
        return CGImageDestinationFinalize(dest) ? out as Data : nil
    }

    static func thumbnail(_ data: Data, size: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: size,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    static func label(_ text: String, in ctx: CGContext, at topLeft: CGPoint) {
        let font = CTFontCreateWithName("Helvetica-Bold" as CFString, 22, nil)
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 1, alpha: 1),
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
        let bounds = CTLineGetTypographicBounds(line, nil, nil, nil)
        let pad = 6.0
        let box = CGRect(x: topLeft.x, y: topLeft.y - 22 - pad * 2, width: bounds + pad * 2, height: 22 + pad * 2)
        ctx.setFillColor(CGColor(gray: 0, alpha: 0.75))
        ctx.fill(box)
        ctx.textPosition = CGPoint(x: box.minX + pad, y: box.minY + pad + 5)
        CTLineDraw(line, ctx)
    }
}

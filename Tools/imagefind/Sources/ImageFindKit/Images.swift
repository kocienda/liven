import CoreGraphics
import CryptoKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// What ImageIO reads of a fetched file: its type, its pixel size, a hash of its bytes and a hash of its look.
public struct ImageInfo: Sendable, Equatable {
    public var type: String
    public var width: Int
    public var height: Int
    public var sha256: String
    /// A difference hash: 64 bits, each whether a pixel of the picture shrunk to 9 by 8 in gray is brighter than the
    /// next to its right. Two pictures of one photograph differ in a few bits whatever their size or encoding.
    public var dhash: UInt64

    public var shortSide: Int { min(width, height) }

    /// The types written as fetched.
    public static let kept: Set<String> = [UTType.jpeg.identifier, UTType.png.identifier, UTType.webP.identifier]
    /// The types read and written again as JPEG, so that every kept file is one a session can open.
    public static let converted: Set<String> = [UTType.heic.identifier, UTType.heif.identifier, UTType.tiff.identifier, UTType.bmp.identifier]

    public var isPhotoType: Bool { Self.kept.contains(type) || Self.converted.contains(type) }

    public var fileExtension: String {
        switch type {
        case UTType.png.identifier: return "png"
        case UTType.webP.identifier: return "webp"
        default: return "jpg"
        }
    }

    public static func inspect(_ data: Data) -> ImageInfo? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil), let type = CGImageSourceGetType(source) as String?,
              CGImageSourceGetCount(source) > 0,
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let w = props[kCGImagePropertyPixelWidth] as? Int, let h = props[kCGImagePropertyPixelHeight] as? Int,
              let hash = dhash(source) else { return nil }
        let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        return ImageInfo(type: type, width: w, height: h, sha256: digest, dhash: hash)
    }

    static func dhash(_ source: CGImageSource) -> UInt64? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 64,
        ]
        guard let thumb = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        var pixels = [UInt8](repeating: 0, count: 9 * 8)
        let drawn = pixels.withUnsafeMutableBytes { buf -> Bool in
            guard let ctx = CGContext(data: buf.baseAddress, width: 9, height: 8, bitsPerComponent: 8, bytesPerRow: 9,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            ctx.interpolationQuality = .high
            ctx.draw(thumb, in: CGRect(x: 0, y: 0, width: 9, height: 8))
            return true
        }
        guard drawn else { return nil }
        var bits: UInt64 = 0
        for y in 0..<8 {
            for x in 0..<8 {
                bits <<= 1
                if pixels[y * 9 + x] > pixels[y * 9 + x + 1] { bits |= 1 }
            }
        }
        return bits
    }

    public static func distance(_ a: UInt64, _ b: UInt64) -> Int { (a ^ b).nonzeroBitCount }

    /// The bytes to write for a kept image: as fetched for JPEG, PNG and WebP, else read and written as JPEG.
    public static func bytesToWrite(_ data: Data, info: ImageInfo) -> Data? {
        if kept.contains(info.type) { return data }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: 0.92] as CFDictionary)
        return CGImageDestinationFinalize(dest) ? out as Data : nil
    }
}

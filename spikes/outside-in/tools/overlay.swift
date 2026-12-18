// overlay: draw the outline of one picture's coverage over another picture.
//
// Writes `base` with, in a color, every pixel where `outline-of` passes from covered to clear: the edge of what it
// holds. Both pictures are the same size. For seeing a fitted model's outline on the photographs it was fitted to.
//
//   overlay <base.png> <outline-of.png> --out <png> [--color <r>,<g>,<b>] [--also <outline-of.png> <r>,<g>,<b>]

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

func fail(_ words: String) -> Never {
    FileHandle.standardError.write(Data("overlay: \(words)\n".utf8))
    exit(1)
}

func bytes(of path: String) -> (width: Int, height: Int, bytes: [UInt8]) {
    guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
        let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
    else { fail("cannot read \(path)") }
    var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
    bytes.withUnsafeMutableBytes { buffer in
        let context = CGContext(
            data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
            bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    }
    return (image.width, image.height, bytes)
}

var arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.count >= 4 else { fail("usage: overlay <base.png> <outline-of.png> --out <png> [--color <r>,<g>,<b>] [--also <outline-of.png> <r>,<g>,<b>]") }
var base = bytes(of: arguments.removeFirst())
var outlines: [(path: String, color: [UInt8])] = [(arguments.removeFirst(), [255, 0, 255])]
var out = ""
while !arguments.isEmpty {
    let flag = arguments.removeFirst()
    guard !arguments.isEmpty else { fail("\(flag) needs a value") }
    switch flag {
    case "--out": out = arguments.removeFirst()
    case "--color": outlines[0].color = arguments.removeFirst().split(separator: ",").compactMap { UInt8($0) }
    case "--also":
        let path = arguments.removeFirst()
        guard !arguments.isEmpty else { fail("--also needs a picture and a color") }
        outlines.append((path, arguments.removeFirst().split(separator: ",").compactMap { UInt8($0) }))
    default: fail("unknown flag \(flag)")
    }
}
guard !out.isEmpty else { fail("--out is required") }

for outline in outlines {
    let top = bytes(of: outline.path)
    guard top.width == base.width, top.height == base.height, outline.color.count == 3 else {
        fail("\(outline.path) is not the base's size, or its color is not r,g,b")
    }
    func covered(_ x: Int, _ y: Int) -> Bool {
        x >= 0 && y >= 0 && x < top.width && y < top.height && top.bytes[(y * top.width + x) * 4 + 3] > 127
    }
    for y in 0..<top.height {
        for x in 0..<top.width where covered(x, y) {
            guard !covered(x - 1, y) || !covered(x + 1, y) || !covered(x, y - 1) || !covered(x, y + 1) else { continue }
            let at = (y * base.width + x) * 4
            for channel in 0..<3 { base.bytes[at + channel] = outline.color[channel] }
            base.bytes[at + 3] = 255
        }
    }
}

let (wide, tall) = (base.width, base.height)
var painted = base.bytes
let result = painted.withUnsafeMutableBytes { buffer -> CGImage? in
    CGContext(
        data: buffer.baseAddress, width: wide, height: tall, bitsPerComponent: 8,
        bytesPerRow: wide * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.makeImage()
}
guard let result,
    let destination = CGImageDestinationCreateWithURL(URL(fileURLWithPath: out) as CFURL, UTType.png.identifier as CFString, 1, nil)
else { fail("cannot write \(out)") }
CGImageDestinationAddImage(destination, result, nil)
guard CGImageDestinationFinalize(destination) else { fail("cannot write \(out)") }

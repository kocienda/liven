// mask: lift a photograph's subject off its background with Apple's Vision framework.
//
// Writes the subject as a PNG on a clear ground, the size asked for, so its coverage is the subject's outline as the
// fitter reads one. Prints how many subjects Vision found and the box of the one kept, the largest.
//
//   mask <photo> --out <png> [--height <px>]

import CoreGraphics
import CoreImage
import Foundation
import ImageIO
import UniformTypeIdentifiers
import Vision

func fail(_ words: String) -> Never {
    FileHandle.standardError.write(Data("mask: \(words)\n".utf8))
    exit(1)
}

var arguments = Array(CommandLine.arguments.dropFirst())
guard !arguments.isEmpty else { fail("usage: mask <photo> --out <png> [--height <px>]") }
let photo = arguments.removeFirst()
var out = ""
var height = 480
while !arguments.isEmpty {
    let flag = arguments.removeFirst()
    guard !arguments.isEmpty else { fail("\(flag) needs a value") }
    switch flag {
    case "--out": out = arguments.removeFirst()
    case "--height": height = Int(arguments.removeFirst()) ?? 480
    default: fail("unknown flag \(flag)")
    }
}
guard !out.isEmpty else { fail("--out is required") }

guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: photo) as CFURL, nil),
    let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
else { fail("cannot read \(photo)") }

let request = VNGenerateForegroundInstanceMaskRequest()
let handler = VNImageRequestHandler(cgImage: image)
do { try handler.perform([request]) } catch { fail("Vision refused the photo: \(error.localizedDescription)") }
guard let found = request.results?.first else { fail("Vision found no subject") }

// Keep the largest subject: each instance's pixels are counted in the low-resolution label mask.
let labels = found.instanceMask
CVPixelBufferLockBaseAddress(labels, .readOnly)
let labelWidth = CVPixelBufferGetWidth(labels), labelHeight = CVPixelBufferGetHeight(labels)
let rowBytes = CVPixelBufferGetBytesPerRow(labels)
let base = CVPixelBufferGetBaseAddress(labels)!.assumingMemoryBound(to: UInt8.self)
var counts = [Int](repeating: 0, count: 256)
for y in 0..<labelHeight { for x in 0..<labelWidth { counts[Int(base[y * rowBytes + x])] += 1 } }
CVPixelBufferUnlockBaseAddress(labels, .readOnly)
let instances = found.allInstances
guard let kept = instances.max(by: { counts[$0] < counts[$1] }) else { fail("Vision found no subject") }

let masked: CVPixelBuffer
do {
    masked = try found.generateMaskedImage(ofInstances: IndexSet(integer: kept), from: handler, croppedToInstancesExtent: true)
} catch { fail("Vision could not cut the subject out: \(error.localizedDescription)") }

let cut = CIImage(cvPixelBuffer: masked)
let scale = Double(height) / cut.extent.height
let scaled = cut.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
let context = CIContext()
guard let result = context.createCGImage(scaled, from: scaled.extent, format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!),
    let destination = CGImageDestinationCreateWithURL(URL(fileURLWithPath: out) as CFURL, UTType.png.identifier as CFString, 1, nil)
else { fail("cannot write \(out)") }
CGImageDestinationAddImage(destination, result, nil)
guard CGImageDestinationFinalize(destination) else { fail("cannot write \(out)") }
print("subjects \(instances.count), kept the largest, cut \(Int(cut.extent.width))×\(Int(cut.extent.height)) of \(image.width)×\(image.height), wrote \(result.width)×\(result.height)")

// A first guess at a turned thing's rings, read straight off the photograph: the subject's width at every row from
// its foot up, in units of 240 to its height, and of those rows the 24 that say the most, found by adding, one at a
// time, the row that stands farthest from the straight lines through the rows already kept. Printed as each kept
// row's share of the height and its width.
let data = result.dataProvider!.data! as Data
let stride = result.bytesPerRow
var profile: [(at: Double, width: Double)] = []
for row in 0..<result.height {
    let y = result.height - 1 - row
    var count = 0
    for x in 0..<result.width where data[y * stride + x * 4 + 3] > 127 { count += 1 }
    profile.append(((Double(row) + 0.5) / Double(result.height), Double(count) * 240 / Double(result.height)))
}
var knots: Set<Int> = [1, profile.count - 2]
while knots.count < 24 {
    let order = knots.sorted()
    var worst = (index: -1, stray: -1.0)
    for (a, b) in zip(order, order.dropFirst()) where b - a > 1 {
        for index in (a + 1)..<b {
            let share = (profile[index].at - profile[a].at) / (profile[b].at - profile[a].at)
            let stray = abs(profile[index].width - (profile[a].width + share * (profile[b].width - profile[a].width)))
            if stray > worst.stray { worst = (index, stray) }
        }
    }
    guard worst.index >= 0 else { break }
    knots.insert(worst.index)
}
print("at " + knots.sorted().map { String(format: "%.4f", profile[$0].at) }.joined(separator: " "))
print("width " + knots.sorted().map { String(format: "%.1f", profile[$0].width) }.joined(separator: " "))

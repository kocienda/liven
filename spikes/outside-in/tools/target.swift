// target: make the picture a head is fitted to, from a front view and a profile.
//
// Each view is a photograph, or a box of one, read by Apple's Vision framework: its subject lifted off the ground and
// its face found. The picture has two square cells, the front view and then the profile, each with the subject's
// outline in gray, set so the face's box is centered and `share` of the cell tall. On the front view the eye at the
// picture's left is painted red, the other green and the lips blue, the marks `make-head.sh flat` paints on the
// model. `--show` writes the photographs themselves laid out the same way.
//
//   target --front <photo>[@x,y,w,h] --profile <photo>[@x,y,w,h] --out <png> [--show <png>] [--cell <px>] [--share <n>]
//
// A box is in the photograph's pixels from its top left.

import CoreGraphics
import CoreImage
import Foundation
import ImageIO
import UniformTypeIdentifiers
import Vision

func fail(_ words: String) -> Never {
    FileHandle.standardError.write(Data("target: \(words)\n".utf8))
    exit(1)
}

var arguments = Array(CommandLine.arguments.dropFirst())
var views: [String: String] = [:]
var out = "", show = ""
var cell = 400
var share = 0.42
while !arguments.isEmpty {
    let flag = arguments.removeFirst()
    guard !arguments.isEmpty else { fail("\(flag) needs a value") }
    let value = arguments.removeFirst()
    switch flag {
    case "--front", "--profile": views[flag] = value
    case "--out": out = value
    case "--show": show = value
    case "--cell": cell = Int(value) ?? cell
    case "--share": share = Double(value) ?? share
    default: fail("unknown flag \(flag)")
    }
}
guard let front = views["--front"], let profile = views["--profile"], !out.isEmpty else {
    fail("usage: target --front <photo>[@x,y,w,h] --profile <photo>[@x,y,w,h] --out <png> [--show <png>] [--cell <px>] [--share <n>]")
}

/// A view read: the photograph (or its box), its subject on a clear ground, and its face.
struct View {
    var photo: CGImage
    var subject: CGImage
    var face: VNFaceObservation
}

func read(_ spec: String) -> View {
    let parts = spec.split(separator: "@", maxSplits: 1).map(String.init)
    guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: parts[0]) as CFURL, nil),
        var image = CGImageSourceCreateImageAtIndex(source, 0, nil)
    else { fail("cannot read \(parts[0])") }
    if parts.count == 2 {
        let box = parts[1].split(separator: ",").compactMap { Double($0) }
        guard box.count == 4, let cut = image.cropping(to: CGRect(x: box[0], y: box[1], width: box[2], height: box[3]))
        else { fail("\(spec): write the box as x,y,w,h inside the photograph") }
        // Drawn again so the cut picture stands alone, with no memory of the one it was cut from.
        let context = CGContext(
            data: nil, width: cut.width, height: cut.height, bitsPerComponent: 8, bytesPerRow: cut.width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(cut, in: CGRect(x: 0, y: 0, width: cut.width, height: cut.height))
        image = context.makeImage()!
    }
    let mask = VNGenerateForegroundInstanceMaskRequest()
    let faces = VNDetectFaceLandmarksRequest()
    let handler = VNImageRequestHandler(cgImage: image)
    do { try handler.perform([mask, faces]) } catch { fail("Vision refused \(spec): \(error.localizedDescription)") }
    guard let found = mask.results?.first else { fail("Vision found no subject in \(spec)") }
    guard let face = faces.results?.max(by: { $0.boundingBox.height < $1.boundingBox.height }) else {
        fail("Vision found no face in \(spec)")
    }
    let lifted: CVPixelBuffer
    do {
        lifted = try found.generateMaskedImage(ofInstances: found.allInstances, from: handler, croppedToInstancesExtent: false)
    } catch { fail("Vision could not cut the subject out of \(spec)") }
    let picture = CIImage(cvPixelBuffer: lifted)
    guard let subject = CIContext().createCGImage(picture, from: picture.extent, format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!)
    else { fail("cannot read the subject of \(spec)") }
    return View(photo: image, subject: subject, face: face)
}

let width = cell * 2, height = cell
func canvas() -> CGContext {
    CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}
/// A color in the canvas's own space, so its bytes are the numbers given.
func exact(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat) -> CGColor {
    CGColor(colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!, components: [red, green, blue, 1])!
}
let outline = canvas(), photos = canvas()
var polygons: [(points: [CGPoint], color: CGColor)] = []

for (index, view) in [read(front), read(profile)].enumerated() {
    let size = CGSize(width: view.photo.width, height: view.photo.height)
    let box = view.face.boundingBox
    let scale = share * Double(cell) / (box.height * size.height)
    let middle = CGPoint(x: box.midX * size.width, y: box.midY * size.height)
    let half = Double(cell) / 2
    let originX: Double = Double(index * cell) + half - Double(middle.x) * scale
    let originY: Double = half - Double(middle.y) * scale
    let origin = CGPoint(x: originX, y: originY)
    let placed = CGRect(x: origin.x, y: origin.y, width: size.width * scale, height: size.height * scale)
    for (context, image) in [(outline, view.subject), (photos, view.photo)] {
        context.saveGState()
        context.clip(to: CGRect(x: index * cell, y: 0, width: cell, height: cell))
        context.draw(image, in: placed)
        context.restoreGState()
    }
    print("\(index == 0 ? "front" : "profile"): \(Int(size.width))×\(Int(size.height)), face box \(Int(box.height * size.height)) px tall, drawn at \(String(format: "%.3f", scale)) times")
    guard index == 0, let marks = view.face.landmarks else { continue }
    func placedPoints(_ region: VNFaceLandmarkRegion2D?) -> [CGPoint] {
        (region?.pointsInImage(imageSize: size) ?? []).map { CGPoint(x: origin.x + $0.x * scale, y: origin.y + $0.y * scale) }
    }
    func middleX(_ points: [CGPoint]) -> Double { points.reduce(0.0) { $0 + Double($1.x) } / Double(points.count) }
    let eyes = [placedPoints(marks.leftEye), placedPoints(marks.rightEye)].filter { !$0.isEmpty }
        .sorted { middleX($0) < middleX($1) }
    guard eyes.count == 2 else { fail("Vision placed no eyes on the front view") }
    polygons.append((eyes[0], exact(1, 0, 0)))
    polygons.append((eyes[1], exact(0, 1, 0)))
    polygons.append((placedPoints(marks.outerLips), exact(0, 0, 1)))
}

// The outline's cells keep the subject's coverage and lose its colors, then take the marks.
let bytes = outline.data!.assumingMemoryBound(to: UInt8.self)
for at in stride(from: 0, to: width * height * 4, by: 4) {
    let gray = UInt8(Int(bytes[at + 3]) * 128 / 255)
    bytes[at] = gray
    bytes[at + 1] = gray
    bytes[at + 2] = gray
}
for polygon in polygons where polygon.points.count > 2 {
    outline.setFillColor(polygon.color)
    outline.addLines(between: polygon.points)
    outline.closePath()
    outline.fillPath()
}

func write(_ context: CGContext, _ path: String) {
    guard let image = context.makeImage(),
        let destination = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)
    else { fail("cannot write \(path)") }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { fail("cannot write \(path)") }
}
write(outline, out)
if !show.isEmpty { write(photos, show) }

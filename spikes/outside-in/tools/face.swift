// face: what Apple's Vision framework says of the faces in a photograph.
//
// Prints each face's box, the way Vision says it is turned (yaw, pitch and roll in degrees) and how many points it
// placed on each feature, and writes the photograph with every point drawn on it.
//
//   face <photo> --out <png>

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import Vision

func fail(_ words: String) -> Never {
    FileHandle.standardError.write(Data("face: \(words)\n".utf8))
    exit(1)
}

let arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.count == 3, arguments[1] == "--out" else { fail("usage: face <photo> --out <png>") }
guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: arguments[0]) as CFURL, nil),
    let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
else { fail("cannot read \(arguments[0])") }

let request = VNDetectFaceLandmarksRequest()
do { try VNImageRequestHandler(cgImage: image).perform([request]) } catch {
    fail("Vision refused the photo: \(error.localizedDescription)")
}
let faces = request.results ?? []
print("faces \(faces.count)")

let width = image.width, height = image.height
let context = CGContext(
    data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
let dot = max(2.0, Double(width) / 300)

func degrees(_ radians: NSNumber?) -> String {
    guard let radians else { return "none" }
    return String(format: "%.1f", radians.doubleValue * 180 / .pi)
}

for face in faces {
    let box = face.boundingBox
    print(
        "box x \(Int(box.minX * Double(width))) y \(Int(box.minY * Double(height))) w \(Int(box.width * Double(width))) h \(Int(box.height * Double(height)))"
            + "  yaw \(degrees(face.yaw)) pitch \(degrees(face.pitch)) roll \(degrees(face.roll))  confidence \(face.confidence)")
    context.setStrokeColor(CGColor(red: 1, green: 1, blue: 0, alpha: 1))
    context.setLineWidth(dot / 2)
    context.stroke(CGRect(x: box.minX * Double(width), y: box.minY * Double(height), width: box.width * Double(width), height: box.height * Double(height)))
    guard let marks = face.landmarks else {
        print("  no landmarks")
        continue
    }
    let regions: [(String, VNFaceLandmarkRegion2D?)] = [
        ("contour", marks.faceContour), ("left eye", marks.leftEye), ("right eye", marks.rightEye),
        ("left brow", marks.leftEyebrow), ("right brow", marks.rightEyebrow), ("nose", marks.nose),
        ("nose crest", marks.noseCrest), ("median line", marks.medianLine), ("outer lips", marks.outerLips),
        ("inner lips", marks.innerLips), ("left pupil", marks.leftPupil), ("right pupil", marks.rightPupil),
    ]
    var said: [String] = []
    context.setFillColor(CGColor(red: 0, green: 1, blue: 0.3, alpha: 1))
    for (name, region) in regions {
        guard let region else { continue }
        let points = region.pointsInImage(imageSize: CGSize(width: width, height: height))
        said.append("\(name) \(points.count)")
        for point in points {
            context.fillEllipse(in: CGRect(x: point.x - dot, y: point.y - dot, width: dot * 2, height: dot * 2))
        }
    }
    print("  " + said.joined(separator: ", "))
}

guard let result = context.makeImage(),
    let destination = CGImageDestinationCreateWithURL(URL(fileURLWithPath: arguments[2]) as CFURL, UTType.png.identifier as CFString, 1, nil)
else { fail("cannot write \(arguments[2])") }
CGImageDestinationAddImage(destination, result, nil)
guard CGImageDestinationFinalize(destination) else { fail("cannot write \(arguments[2])") }

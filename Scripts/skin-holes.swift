// skin-holes <png>: counts the bone seen through skin in a picture of the skull drawn for `Scripts/check-skin.sh`,
// with the face's bone magenta and the braincase green. A pixel counts when it is bone, or the skin's inside color,
// and no path of bone or ground reaches it from the picture's edge: bone inside the skin's outline. The whole
// picture is counted and never a box about the eye, since a box once missed a sliver three pixels outside it
// (`notes/skin/brow-readings.md`, q116). Prints `<face> <braincase> <inside>`.
import CoreGraphics
import Foundation
import ImageIO

let arguments = CommandLine.arguments
guard arguments.count == 2,
      let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: arguments[1]) as CFURL, nil),
      let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
    FileHandle.standardError.write(Data("usage: skin-holes <png>\n".utf8))
    exit(2)
}
let w = image.width, h = image.height
var bytes = [UInt8](repeating: 0, count: w * h * 4)
let context = CGContext(data: &bytes, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))

typealias Color = (r: Int, g: Int, b: Int)
func color(_ k: Int) -> Color { (Int(bytes[k * 4]), Int(bytes[k * 4 + 1]), Int(bytes[k * 4 + 2])) }
func near(_ p: Color, _ q: Color, _ t: Int) -> Bool { abs(p.r - q.r) <= t && abs(p.g - q.g) <= t && abs(p.b - q.b) <= t }
/// 1 for the face's bone, 2 for the braincase, 0 for anything else.
func bone(_ p: Color) -> Int { p.r > 90 && p.b > 90 && p.g < 40 ? 1 : (p.g > 90 && p.r < 40 && p.b < 40 ? 2 : 0) }
let ground: Color = (0x2f, 0x4f, 0x5a), inside: Color = (0x7a, 0x3a, 0x30)

// Everything bone or ground that the picture's edge reaches is outside the skin.
var outside = [Bool](repeating: false, count: w * h), stack: [Int] = []
for x in 0..<w { stack.append(x); stack.append((h - 1) * w + x) }
for y in 0..<h { stack.append(y * w); stack.append(y * w + w - 1) }
while let k = stack.popLast() {
    if outside[k] { continue }
    let p = color(k)
    guard bone(p) > 0 || near(p, ground, 12) else { continue }
    outside[k] = true
    let x = k % w, y = k / w
    if x > 0 { stack.append(k - 1) }
    if x < w - 1 { stack.append(k + 1) }
    if y > 0 { stack.append(k - w) }
    if y < h - 1 { stack.append(k + w) }
}

var face = 0, braincase = 0, within = 0
for k in 0..<(w * h) where !outside[k] {
    let p = color(k)
    switch bone(p) {
    case 1: face += 1
    case 2: braincase += 1
    default: if near(p, inside, 6) { within += 1 }
    }
}
print("\(face) \(braincase) \(within)")

import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import PartsKit

/// The contour check held to its own word: a model that is the traced shape passes, and each copy of it bent past
/// the bound is refused. A check that passes a known-wrong model checks nothing, so every way the check claims to
/// fail has a model here made wrong in just that way.
///
/// The trace is an ellipse 1 unit by 1.4 with a round hole of 0.3 in its middle, at 100 px a unit. Each still is
/// drawn here, the model white on a black ground, as a view's still shows it.
final class CheckMutantsTests: XCTestCase {
    /// How a model differs from the trace: its outline stretched across, pushed out in a bump of `bump` units at its
    /// right side, moved across by `shift` units, and its hole's radius (0 for none).
    struct Model {
        var stretch = 1.0
        var bump = 0.0
        var shift = 0.0
        var hole = 0.3
    }

    static let side = 480
    static let unit = 100.0

    static func outline(_ model: Model = Model(), count: Int = 720) -> [(x: Double, y: Double)] {
        (0..<count).map { k in
            let t = 2 * Double.pi * Double(k) / Double(count)
            // The bump is a smooth rise over a sixth of a turn about the right side.
            let near = max(0, cos(3 * min(t, 2 * .pi - t)))
            let r = 1 + model.bump * (min(t, 2 * .pi - t) < .pi / 6 ? near : 0)
            return (model.shift + model.stretch * r * cos(t), 1.4 * r * sin(t))
        }
    }

    static func ring(_ radius: Double, count: Int) -> [(x: Double, y: Double)] {
        (0..<count).map { k in
            let t = 2 * Double.pi * Double(k) / Double(count)
            return (radius * cos(t), radius * sin(t))
        }
    }

    /// Draws a model as a view's still: white on black, the picture's rows running down as a still's do.
    static func draw(_ model: Model, to path: String) throws {
        let side = Self.side
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let context = try XCTUnwrap(CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4, space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setShouldAntialias(false)
        context.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: side, height: side))
        func fill(_ points: [(x: Double, y: Double)], white: Bool) {
            let placed = points.map { CGPoint(x: Double(side) / 2 + $0.x * unit, y: Double(side) / 2 + $0.y * unit) }
            context.setFillColor(CGColor(red: white ? 1 : 0, green: white ? 1 : 0, blue: white ? 1 : 0, alpha: 1))
            context.addLines(between: placed)
            context.closePath()
            context.fillPath()
        }
        fill(outline(model), white: true)
        if model.hole > 0 { fill(ring(model.hole, count: 360), white: false) }
        let image = try XCTUnwrap(context.makeImage())
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(
            URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
    }

    /// A checkout whose one view's trace is the true shape, with the still drawn of the model given, and the check
    /// run on it.
    func check(_ model: Model) throws -> ContourCheck {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("parts-\(UUID().uuidString)").path
        let was = fm.currentDirectoryPath
        try fm.createDirectory(atPath: root + "/parts", withIntermediateDirectories: true)
        fm.changeCurrentDirectoryPath(root)
        defer {
            fm.changeCurrentDirectoryPath(was)
            try? fm.removeItem(atPath: root)
        }
        try "method cage-grid\nview front\n".write(toFile: "parts/knob.spec", atomically: true, encoding: .utf8)
        let method = CageGridMethod(subject: try Subject(name: "knob"))
        for folder in [method.folder, method.contours, method.stills, method.scratch] {
            try fm.createDirectory(atPath: folder, withIntermediateDirectories: true)
        }
        func lines(_ points: [(x: Double, y: Double)]) -> String {
            points.map { String(format: "%.4f %.4f", $0.x, $0.y) }.joined(separator: "\n")
        }
        let trace = "outline\n\(lines(Self.outline(count: 48)))\n\nhole closed\n\(lines(Self.ring(0.3, count: 24)))\n"
        try trace.write(toFile: "\(method.contours)/front.txt", atomically: true, encoding: .utf8)
        try "unused front outline the test reads it as an edge alone\nunused front hole the test reads it as an edge alone\n"
            .write(toFile: method.contoursSpec, atomically: true, encoding: .utf8)
        let middle = Self.side / 2
        try "ground #000000\nview front \(middle) \(middle) \(Int(Self.unit)) \(Int(Self.unit))\nedge front outline hole\n"
            .write(toFile: method.viewsSpec, atomically: true, encoding: .utf8)
        try "[cast-member]\n".write(toFile: method.member, atomically: true, encoding: .utf8)
        try "size = [\(Self.side), \(Self.side)]\n".write(toFile: method.movie("front"), atomically: true, encoding: .utf8)
        let past = Date(timeIntervalSinceNow: -3600)
        for path in [method.member, method.movie("front")] {
            try fm.setAttributes([.modificationDate: past], ofItemAtPath: path)
        }
        try Self.draw(model, to: method.still("front"))
        return try ContourCheck(method: method)
    }

    func testTheTracedShapePasses() throws {
        let check = try check(Model())
        XCTAssertTrue(check.passed, check.report().joined(separator: "\n"))
        XCTAssertEqual(check.readings.map(\.curve), ["outline", "hole"])
    }

    func testAModelWithinTheBoundPasses() throws {
        // 2% wider, and moved a tenth of a unit, which the fit takes out as the crop's placing.
        let check = try check(Model(stretch: 1.02, shift: 0.1))
        XCTAssertTrue(check.passed, check.report().joined(separator: "\n"))
    }

    func testEachModelBentPastTheBoundIsRefused() throws {
        let wrong: [(String, Model, String)] = [
            ("wider by 15%, its height as traced", Model(stretch: 1.15), "outline"),
            ("narrower by 15%, its height as traced", Model(stretch: 0.85), "outline"),
            ("wider by 30%", Model(stretch: 1.3), "outline"),
            ("a bump of a fifth of a unit at one side", Model(bump: 0.2), "outline"),
            ("moved half a unit across", Model(shift: 0.5), "outline"),
            ("a hole half as large again across and more", Model(hole: 0.5), "hole"),
            ("a hole half the size", Model(hole: 0.15), "hole"),
        ]
        for (what, model, curve) in wrong {
            let check = try check(model)
            XCTAssertFalse(check.passed, "passed a model \(what):\n\(check.report().joined(separator: "\n"))")
            XCTAssertEqual(check.readings.first { $0.curve == curve }?.ok, false,
                           "\(what) is a fault of the \(curve):\n\(check.report().joined(separator: "\n"))")
        }
    }

    func testAModelWithNoHoleWhereOneIsTracedIsRefused() throws {
        let check = try check(Model(hole: 0))
        XCTAssertFalse(check.passed)
        XCTAssertTrue(check.problems.contains { $0.contains("no closed hole") }, check.report().joined(separator: "\n"))
    }
}

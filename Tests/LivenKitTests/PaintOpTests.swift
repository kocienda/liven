import CoreGraphics
import Foundation
@testable import LivenKit
import LivenEngine
import XCTest

/// What the outlined kinds say they paint: the marks their `draw` makes, as data.
final class PaintOpTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func scene(_ text: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: "size = [400, 300]\nend = 2\n" + text, at: package.appendingPathComponent("Examples/hello.toml")) as? Scene)
    }

    /// The frame the first shape of `text` is handed at `t`, and the shape.
    func first(_ text: String, at t: Double = 0) throws -> (shape: Shape, frame: ShapeFrame, env: Env) {
        let scene = try scene(text)
        let a = try XCTUnwrap(scene.actors.first)
        let (p, since) = try XCTUnwrap(scene.pose(a, t))
        let shape = try XCTUnwrap(scene.framedShape(a, p))
        return (shape, scene.shapeFrame(a, p, since: since, at: t, shown: scene.typed(a, t), scale: 1), scene.env)
    }

    /// The operations of the first shape of `text`, each as a word.
    func marks(_ text: String, at t: Double = 0) throws -> [String] {
        let (shape, frame, env) = try first(text, at: t)
        return try shape.ops(frame, env).map { op in
            switch op {
            case .fill: "fill"
            case .stroke: "stroke"
            case .image: "image"
            case .beginClip: "clip"
            case .endClip: "unclip"
            default: "other"
            }
        }
    }

    func testEachOutlinedKindSaysItsFillThenItsStroke() throws {
        let stroked = "stroke = \"ink\"\nstroke_width = 4\n"
        let kinds = [
            "rect": "kind = \"rect\"\nat = [200, 150]\nsize = [100, 60]\n",
            "disc": "kind = \"disc\"\nat = [200, 150]\nsize = [80, 80]\n",
            "path": "kind = \"path\"\nd = \"M 0 0 H 10 V 10 Z\"\nbox = [10, 10]\ncolor = \"blue\"\nat = [200, 150]\nsize = [80, 80]\n",
            "limb": "kind = \"limb\"\nfrom = [100, 100]\nto = [200, 200]\nwidth = [40, 20]\n",
            "arc": "kind = \"arc\"\nangles = [0, 200]\nclose = \"pie\"\ncolor = \"blue\"\nat = [200, 150]\nsize = [80, 80]\n",
            "polygon": "kind = \"polygon\"\nsides = 5\ncolor = \"blue\"\nat = [200, 150]\nsize = [80, 80]\n",
            "star": "kind = \"star\"\npoints = 5\ncolor = \"blue\"\nat = [200, 150]\nsize = [80, 80]\n",
        ]
        for (kind, text) in kinds.sorted(by: { $0.key < $1.key }) {
            XCTAssertEqual(try marks("[[shape]]\n" + text), ["fill"], kind)
            XCTAssertEqual(try marks("[[shape]]\n" + text + stroked), ["fill", "stroke"], "a stroked \(kind)")
            XCTAssertEqual(try marks("[[shape]]\n" + text + stroked + "fill = false\n"), ["stroke"], "\(kind) with no fill")
        }
        // A line is its stroke alone.
        XCTAssertEqual(try marks("[[shape]]\nkind = \"line\"\nfrom = [100, 100]\nto = [300, 100]\n"), ["stroke"])
    }

    func testACoreIsASecondStrokeDownTheSameOutline() throws {
        let (shape, frame, env) = try first("[[shape]]\nkind = \"line\"\nfrom = [100, 100]\nto = [300, 100]\nstroke = \"ink\"\nstroke_width = 20\ncore = \"red\"\ncore_width = 8\ncap = \"butt\"\ndash = [6, 4]\n")
        let ops = try shape.ops(frame, env)
        guard ops.count == 2, case let .stroke(line, outer, _, _, _) = ops[0], case let .stroke(core, inner, _, _, _) = ops[1] else {
            return XCTFail("a line with a core is two strokes, not \(ops)")
        }
        XCTAssertEqual(outer, StrokeStyle(width: 20, cap: .butt, join: .round, dash: [6, 4]))
        XCTAssertEqual(inner, StrokeStyle(width: 8, cap: .butt, join: .round, dash: [6, 4]))
        XCTAssertEqual(line.boundingBoxOfPath, core.boundingBoxOfPath)
    }

    func testAStrokeAFormulaHoldsToNoWidthIsNoMark() throws {
        let text = "[[shape]]\nkind = \"rect\"\nfill = false\nstroke = \"ink\"\nat = [200, 150]\nsize = [100, 60]\nframe = { stroke_width = \"= 0\" }\n"
        XCTAssertEqual(try marks(text), [])
    }

    func testAFillCarriesItsRuleAndItsBox() throws {
        let (shape, frame, env) = try first("[[shape]]\nkind = \"path\"\nd = \"M 0 0 H 10 V 10 H 0 Z M 3 3 H 7 V 7 H 3 Z\"\nbox = [10, 10]\nrule = \"evenodd\"\ncolor = \"blue\"\nat = [200, 150]\nsize = [80, 60]\n")
        let ops = try shape.ops(frame, env)
        guard ops.count == 1, case let .fill(path, rule, ink, box) = ops[0] else { return XCTFail("\(ops)") }
        XCTAssertEqual(rule, .evenOdd)
        XCTAssertEqual(box, CGSize(width: 80, height: 60))
        // About the shape's origin, where `draw` adds it.
        XCTAssertEqual(path.boundingBoxOfPath, CGRect(x: -40, y: -30, width: 80, height: 60))
        guard case .color = ink else { return XCTFail("a flat fill, not \(ink)") }
    }

    func testAHalfDrawnStrokeIsHalfAsLong() throws {
        let text = "[[shape]]\nkind = \"path\"\nd = \"M 0 0 C 30 0 70 100 100 100\"\nbox = [100, 100]\nstroke = \"ink\"\nat = [200, 150]\nsize = [200, 100]\n"
        var (shape, frame, env) = try first(text)
        func length() throws -> Double {
            let ops = try shape.ops(frame, env)
            guard ops.count == 1, case let .stroke(path, _, _, _, _) = ops[0] else { XCTFail("\(ops)"); return 0 }
            return PathMeasure(path).length
        }
        let whole = try length()
        XCTAssertGreaterThan(whole, 200)
        frame.drawn = 0.5
        XCTAssertEqual(try length(), whole / 2, accuracy: whole * 0.01)
        frame.drawn = 0
        XCTAssertEqual(try shape.ops(frame, env).count, 0)
    }

    func testEveryOtherKindSaysTheMarksItsDrawMakes() throws {
        func shape(_ keys: String) -> String { "[[shape]]\nat = [200, 150]\nsize = [100, 60]\n" + keys }
        // A window: its flat, then inside its outline its bar, its dots and its numeral.
        XCTAssertEqual(try marks(shape("kind = \"window\"\n")), ["fill", "clip", "fill", "fill", "unclip"])
        XCTAssertEqual(try marks(shape("kind = \"window\"\nnumeral = \"7\"\n")), ["fill", "clip", "fill", "fill", "fill", "unclip"])
        // A pill: its capsule, its glyph's two marks and its word.
        XCTAssertEqual(try marks(shape("kind = \"pill\"\n")), ["fill"])
        XCTAssertEqual(try marks(shape("kind = \"pill\"\nglyph = \"session\"\nword = \"a\"\n")), ["fill", "stroke", "fill", "fill"])
        XCTAssertEqual(try marks(shape("kind = \"pill\"\nglyph = \"commit\"\n")), ["fill", "stroke", "stroke"])
        // A page and its fold; as a row, the small page and the bar in the fold's place.
        XCTAssertEqual(try marks(shape("kind = \"page\"\n")), ["fill", "fill"])
        XCTAssertEqual(try marks(shape("kind = \"page\"\nmove = { at = 0, dur = 1, to = [200, 150], morph = true }\n"), at: 1.5), ["fill", "fill", "fill"])
        // A settled mark is a dot in a ring; a live one its figure and, from its birth, the pulse it sheds.
        XCTAssertEqual(try marks(shape("kind = \"mark\"\nstate = \"done\"\n")), ["fill", "stroke"])
        XCTAssertEqual(try marks(shape("kind = \"mark\"\nstate = \"working\"\n"), at: 0.5), ["fill", "stroke"])
        XCTAssertEqual(try marks(shape("kind = \"wave\"\n")), ["fill"])
        XCTAssertEqual(try marks(shape("kind = \"laptop\"\n")).count, 8)
        XCTAssertEqual(try marks(shape("kind = \"laptop\"\ntip = 0\n")).count, 2)
        // A symbol is its picture in its color, fitted inside the box.
        let (symbol, frame, env) = try first(shape("kind = \"symbol\"\nname = \"star.fill\"\ncolor = \"#ff0000\"\n"))
        let ops = try symbol.ops(frame, env)
        guard ops.count == 1, case let .image(image, rect, tint, opacity) = ops[0] else { return XCTFail("\(ops)") }
        XCTAssertEqual(tint?.components?.prefix(3).map { Double($0) }, [1, 0, 0])
        XCTAssertEqual(opacity, 1)
        XCTAssertEqual(rect.midX, 0, accuracy: 1e-9)
        XCTAssertEqual(max(rect.width / 100, rect.height / 60), 1, accuracy: 1e-9)
        XCTAssertEqual(rect.width / rect.height, Double(image.width) / Double(image.height), accuracy: 1e-9)
    }

    // MARK: Text

    let word = "[[shape]]\nkind = \"text\"\ntext = \"Hi\"\nfont = \"IBM Plex Sans\"\ncolor = \"#ff0000\"\nat = [200, 150]\nsize = [300, 100]\n"

    func testWord() throws {
        // A line in one color: one fill of the whole line's outline.
        var (shape, frame, env) = try first(word)
        let text = try XCTUnwrap(shape as? Word)
        var ops = try shape.ops(frame, env)
        guard ops.count == 1, case let .fill(whole, rule, _, _) = ops[0] else { return XCTFail("\(ops)") }
        XCTAssertEqual(rule, .winding)
        XCTAssertFalse(whole.isEmpty)
        XCTAssertEqual(whole, text.outline(h: frame.h, shown: nil))

        // Typing on: only the letters shown, each where it stands in the whole line.
        frame.typed = 1
        ops = try shape.ops(frame, env)
        guard ops.count == 1, case let .fill(start, _, _, _) = ops[0] else { return XCTFail("\(ops)") }
        XCTAssertEqual(start, text.outline(h: frame.h, shown: 1))
        XCTAssertEqual(start.boundingBoxOfPath.minX, whole.boundingBoxOfPath.minX, accuracy: 1e-6)
        XCTAssertLessThan(start.boundingBoxOfPath.maxX, whole.boundingBoxOfPath.maxX - 1)

        // By hand, at a share inside the second letter: that letter inside its pen's line, then the first whole.
        (shape, frame, env) = try first(word + "draw = { at = 0, dur = 2, ease = \"linear\", pen = \"hand\" }\n", at: 1)
        let hand = try XCTUnwrap(shape as? Word)
        let letters = hand.handLetters(h: frame.h)
        XCTAssertEqual(letters.count, 2)
        let total = letters.reduce(0) { $0 + $1.weight }
        frame.drawn = (letters[0].weight + letters[1].weight / 2) / total
        ops = try shape.ops(frame, env)
        guard ops.count == 4, case let .beginClip(inside, _) = ops[0], case let .fill(writing, _, _, _) = ops[1], case .endClip = ops[2], case let .fill(finished, _, _, _) = ops[3] else {
            return XCTFail("\(ops)")
        }
        XCTAssertEqual(writing, letters[1].outline)
        XCTAssertEqual(finished.boundingBoxOfPath, letters[0].outline.boundingBoxOfPath)
        XCTAssertFalse(inside.isEmpty)
        // Nothing is written yet at no share at all.
        frame.drawn = 0
        XCTAssertEqual(try shape.ops(frame, env).count, 0)
    }

    func testAStrokedLineIsItsFillThenItsStrokeAndADrawWritesItsLetters() throws {
        XCTAssertEqual(try marks(word + "stroke = \"ink\"\nstroke_width = 4\n"), ["fill", "stroke"])
        // Half way through a draw with no stroke: the first letter filled, the second under a thin round pen.
        var (shape, frame, env) = try first(word + "draw = { at = 0, dur = 2, ease = \"linear\" }\n", at: 1)
        frame.drawn = 0.75
        let ops = try shape.ops(frame, env)
        guard ops.count == 2, case .fill = ops[0], case let .stroke(_, pen, _, _, _) = ops[1] else { return XCTFail("\(ops)") }
        XCTAssertEqual(pen, StrokeStyle(width: max(1, frame.h * Word.pen), cap: .round, join: .round))
        // With a stroke of its own the stroke runs to the share drawn.
        (shape, frame, env) = try first(word + "stroke = \"ink\"\ndraw = { at = 0, dur = 2, ease = \"linear\" }\n", at: 1)
        frame.drawn = 0.75
        XCTAssertEqual(try shape.ops(frame, env).map { if case .stroke = $0 { "stroke" } else { "fill" } }, ["fill", "stroke"])
    }

    func testAColorGlyphIsAPictureWhereItStands() throws {
        let (shape, frame, env) = try first("[[shape]]\nkind = \"text\"\ntext = \"a🙂\"\ncolor = \"#ff0000\"\nat = [200, 150]\nsize = [300, 100]\n")
        let ops = try shape.ops(frame, env)
        guard ops.count == 2, case let .fill(letter, _, _, _) = ops[0], case let .image(image, rect, tint, opacity) = ops[1] else { return XCTFail("\(ops)") }
        XCTAssertNil(tint)
        XCTAssertEqual(opacity, 1)
        // To the right of the letter, about as tall as the line, drawn at the next power of two up.
        XCTAssertGreaterThan(rect.minX, letter.boundingBoxOfPath.midX)
        XCTAssertEqual(rect.height, 100, accuracy: 40)
        XCTAssertGreaterThanOrEqual(image.height, 100)
        XCTAssertLessThanOrEqual(image.height, 180)
        // Its shadow follows the picture's alpha, so it is cast from the flattened line.
        XCTAssertEqual(FramePlan.way(ops, opacity: 1, shadow: nil), .direct)
        XCTAssertEqual(FramePlan.way([ops[1]], opacity: 1, shadow: PaintShadow(dx: 0, dy: 4, blur: 0, color: SIMD4(0, 0, 0, 1))), .layered)
    }
}

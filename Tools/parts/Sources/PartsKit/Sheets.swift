import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Where the model stands in one view: its turn, degrees about x, then y, then z, its size and its place on the
/// picture, as a subject's spec frames it: `view <name> turn <x> <y> <z> size <n> at <x> <y>`.
public struct Framing: Equatable {
    public var turn: [Double]
    public var size: Double
    public var at: [Double]

    init(_ words: [String], place: String) throws {
        let shape = "\(place): a view's framing is `turn <x> <y> <z> size <n> at <x> <y>`"
        var turn: [Double]?, size: Double?, at: [Double]?
        var rest = words[...]
        func numbers(_ count: Int) throws -> [Double] {
            let taken = rest.prefix(count).compactMap(Double.init)
            guard taken.count == count else { throw PartsError(shape) }
            rest = rest.dropFirst(count)
            return taken
        }
        while let key = rest.first {
            rest = rest.dropFirst()
            switch key {
            case "turn" where turn == nil: turn = try numbers(3)
            case "size" where size == nil: size = try numbers(1)[0]
            case "at" where at == nil: at = try numbers(2)
            default: throw PartsError(shape)
            }
        }
        guard let turn, let size, let at, size > 0 else { throw PartsError(shape) }
        (self.turn, self.size, self.at) = (turn, size, at)
    }
}

/// Liven, as the sheets draw with it: the incremental build at the checkout's root, by its absolute path and never
/// from the environment (`Ground`).
public enum Liven {
    public static var binary: String {
        "\(Ground.here)/.build/incremental/debug/liven"
    }

    /// Draws a movie's first frame into a picture; a failure throws what Liven said.
    public static func still(movie: String, props: String, out: String) throws {
        guard FileManager.default.isExecutableFile(atPath: binary) else {
            throw PartsError("no Liven at \(binary): build it with `swift build -c debug --scratch-path .build/incremental -Xswiftc -O --product liven`")
        }
        let process = Ground.process(binary, ["still", movie, "--styles", "reels/styles", "--props", props, "--at", "0", "--out", out])
        let errors = Pipe()
        process.standardError = errors
        process.standardOutput = FileHandle.nullDevice
        try process.run()
        let said = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw PartsError("liven could not draw \(movie): \(said.trimmingCharacters(in: .whitespacesAndNewlines))") }
    }
}

/// Every picture a looker or the user is shown, drawn and tiled by the tool from the subject's declared views,
/// framings and switches, so no session composes what a looker sees and no part writes a tiling tool of its own:
///
/// - the aim's stills, each view's movie of its method, and the aim's judge sheet, `scratch/<subject>/out/aim/judge.png`,
///   a row a view: the still beside the view's photograph;
/// - for a pass, in `scratch/<subject>/out/<pass>/`: the model's stills, a view each, and `judge.png`, a row a view: the
///   model, the aim's still and the photograph; `under.png`, a row a view: the model with its skin off beside it with
///   its skin on; and `alone.png`, the model in the first view with nothing beside it and no label;
/// - the paired sheets, `a.png` and `b.png` in the later pass's folder: the two passes' judge sheets, in an order the
///   tool chooses and writes to the ledger before anyone looks.
public struct Sheets {
    public let subject: Subject
    public init(subject: Subject) { self.subject = subject }

    /// A pass's folder of pictures.
    public func folder(_ pass: String) -> String { "scratch/\(subject.name)/out/\(pass)" }

    // MARK: the aim

    /// Draws each declared view's still of the aim from its method's movie.
    public func drawAim() throws -> [String] {
        let method = try subject.requireMethod()
        guard !subject.views.isEmpty else { throw PartsError("\(subject.spec) declares no view") }
        try FileManager.default.createDirectory(atPath: method.stills, withIntermediateDirectories: true)
        let stills = try subject.views.map { view in
            let movie = method.movie(view)
            guard FileManager.default.fileExists(atPath: movie) else { throw PartsError("no movie of the view `\(view)`: \(movie)") }
            let still = "\(method.stills)/\(view).png"
            try Liven.still(movie: movie, props: method.folder, out: still)
            return still
        }
        method.drawOverlays()
        return stills
    }

    /// The aim's judge sheet, its stills drawn first.
    public func aimJudge() throws -> String {
        let stills = try drawAim()
        let rows = try zip(subject.views, stills).map { view, still in Tiling.Row(label: view, cells: [still, try photograph(view)]) }
        let out = "\(folder("aim"))/judge.png"
        try Tiling.write(rows, to: out)
        return out
    }

    // MARK: a pass

    /// The view's photograph, chosen at Look.
    func photograph(_ view: String) throws -> String {
        guard let found = subject.file(in: subject.pairs, for: view) else {
            throw PartsError("no photograph of the view `\(view)` in \(subject.pairs)")
        }
        return found
    }

    /// The movie of the model in one view, as `parts/tools.md` writes one, with the subject's switches.
    public func movie(view: String, skinOff: Bool) throws -> String {
        guard let model = subject.model else { throw PartsError("\(subject.spec) names no model: add `model <member>`") }
        guard let framing = subject.framings[view] else {
            throw PartsError("\(subject.spec) does not frame the view `\(view)`: write `view \(view) turn <x> <y> <z> size <n> at <x> <y>`")
        }
        let member = ((model as NSString).lastPathComponent as NSString).deletingPathExtension
        let with = subject.switches.map { "\($0.name) = \(skinOff && $0.name == subject.skin ? "0" : $0.value)" }
        func list(_ values: [Double]) -> String { "[" + values.map { String(format: "%g", $0) }.joined(separator: ", ") + "]" }
        return """
            # The model of \(subject.name) in the view \(view)\(skinOff ? ", its skin off" : ""), written by `parts sheet` from \(subject.spec).
            size = [1000, 1000]
            fps = 2
            end = 1
            [style]
            name = "neomod"
            [light]
            sky = "#d9cdb4"
            from = [-0.3, 0.85, 0.55]
            [camera]
            kind = "orthographic"
            at = [500, 500, 10000]
            look = [500, 500, 0]
            lens = 360
            [[shape]]
            cast-member = "\(member)"
            at = \(list(framing.at))
            size = \(String(format: "%g", framing.size))
            turn = \(list(framing.turn))
            with = { \(with.joined(separator: ", ")) }

            """
    }

    /// Draws the model's stills for a pass, `<view>.png` and, with a skin declared, `<view>-under.png`.
    public func drawModel(_ pass: String) throws -> [String] {
        guard let model = subject.model else { throw PartsError("\(subject.spec) names no model: add `model <member>`") }
        guard !subject.views.isEmpty else { throw PartsError("\(subject.spec) declares no view") }
        let out = folder(pass)
        try FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
        var drawn: [String] = []
        for view in subject.views {
            for skinOff in subject.skin == nil ? [false] : [false, true] {
                let name = skinOff ? "\(view)-under" : view
                let file = "\(out)/\(name).liven"
                try movie(view: view, skinOff: skinOff).write(toFile: file, atomically: true, encoding: .utf8)
                try Liven.still(movie: file, props: (model as NSString).deletingLastPathComponent, out: "\(out)/\(name).png")
                drawn.append("\(out)/\(name).png")
            }
        }
        return drawn
    }

    /// Draws a pass's stills and its sheets: `judge.png`, `under.png` where a skin is declared, and `alone.png`.
    public func pass(_ pass: String) throws -> [String] {
        guard pass != "aim", pass.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" }) else {
            throw PartsError("a pass's name is letters, numbers and `-`, and not `aim`")
        }
        _ = try drawModel(pass)
        let aim = try drawAim()
        let out = folder(pass)
        let judge = try zip(subject.views, aim).map { view, still in
            Tiling.Row(label: view, cells: ["\(out)/\(view).png", still, try photograph(view)])
        }
        try Tiling.write(judge, to: "\(out)/judge.png")
        var sheets = ["\(out)/judge.png"]
        if subject.skin != nil {
            let under = subject.views.map { Tiling.Row(label: $0, cells: ["\(out)/\($0)-under.png", "\(out)/\($0).png"]) }
            try Tiling.write(under, to: "\(out)/under.png")
            sheets.append("\(out)/under.png")
        }
        let alone = "\(out)/alone.png"
        try? FileManager.default.removeItem(atPath: alone)
        try FileManager.default.copyItem(atPath: "\(out)/\(subject.views[0]).png", toPath: alone)
        return sheets + [alone]
    }

    // MARK: the paired sheets

    /// Writes the paired sheets of a pass: the judge sheet before it and its own as `a.png` and `b.png` in its folder,
    /// in an order chosen here and written to the ledger (`pair <after> <before> a=before|after`) before anyone looks.
    public func pair(before: String, after: String, date: String, afterFirst: Bool = .random()) throws -> (a: String, b: String) {
        let sheets = [before, after].map { "\(folder($0))/judge.png" }
        for sheet in sheets where !FileManager.default.fileExists(atPath: sheet) {
            throw PartsError("no judge sheet \(sheet): draw it with `just parts sheet \(subject.name) <pass>`")
        }
        let (a, b) = ("\(folder(after))/a.png", "\(folder(after))/b.png")
        let order = afterFirst ? [sheets[1], sheets[0]] : sheets
        for (from, to) in zip(order, [a, b]) {
            try? FileManager.default.removeItem(atPath: to)
            try FileManager.default.copyItem(atPath: from, toPath: to)
        }
        var ledger = Ledger(subject: subject)
        try ledger.append("pair", "\(after) \(before) a=\(afterFirst ? "after" : "before")", date: date)
        return (a, b)
    }
}

extension Sheets {
    /// Whether two pictures are the same pixels: each drawn into 8-bit RGBA at its own size and compared. A file that
    /// does not read as a picture is compared by its bytes.
    public static func samePixels(_ a: String, _ b: String) -> Bool {
        func pixels(_ path: String) -> Data? {
            guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
                  let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
            let (width, height) = (image.width, image.height)
            var data = Data(count: width * height * 4)
            let drawn: Bool = data.withUnsafeMutableBytes { raw in
                guard let context = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                              bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
                context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
                return true
            }
            return drawn ? Data("\(width)x\(height)".utf8) + data : nil
        }
        let fm = FileManager.default
        guard fm.fileExists(atPath: a), fm.fileExists(atPath: b) else { return false }
        if let left = pixels(a), let right = pixels(b) { return left == right }
        return fm.contents(atPath: a) == fm.contents(atPath: b)
    }
}

/// Pictures tiled as one sheet: a row each, its label in a band above it, every cell one size with each picture fitted
/// whole inside it.
public enum Tiling {
    public struct Row {
        public var label: String
        public var cells: [String]
    }

    public static let cell = 700
    static let band = 44

    public static func write(_ rows: [Row], to path: String) throws {
        guard !rows.isEmpty else { throw PartsError("a sheet has no rows") }
        let columns = rows.map(\.cells.count).max() ?? 1
        let width = columns * cell, height = rows.count * (cell + band)
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw PartsError("could not make a sheet of \(width) by \(height)") }
        context.setFillColor(CGColor(gray: 0.18, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.interpolationQuality = .high
        for (r, row) in rows.enumerated() {
            let top = height - r * (cell + band)
            label(row.label, in: context, x: 12, baseline: top - 31)
            for (c, file) in row.cells.enumerated() {
                guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: file) as CFURL, nil),
                      let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
                else { throw PartsError("could not read the picture \(file)") }
                let k = min(Double(cell - 8) / Double(image.width), Double(cell - 8) / Double(image.height))
                let w = Double(image.width) * k, h = Double(image.height) * k
                let x = Double(c * cell) + (Double(cell) - w) / 2, y = Double(top - band - cell) + (Double(cell) - h) / 2
                context.draw(image, in: CGRect(x: x, y: y, width: w, height: h))
            }
        }
        let folder = (path as NSString).deletingLastPathComponent
        if !folder.isEmpty { try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true) }
        guard let image = context.makeImage(),
              let destination = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { throw PartsError("could not write \(path)") }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw PartsError("could not write \(path)") }
    }

    static func label(_ text: String, in context: CGContext, x: Int, baseline: Int) {
        let font = CTFontCreateWithName("Helvetica" as CFString, 26, nil)
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 0.92, alpha: 1),
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
        context.textPosition = CGPoint(x: x, y: baseline)
        CTLineDraw(line, context)
    }
}

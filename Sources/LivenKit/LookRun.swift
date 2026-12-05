import CoreGraphics
import Foundation
import ImageIO

/// A run of the looks check over a set: each look drawn again and compared with its reference by how it looks
/// (`check`), or drawn and written as the reference (`accept`). The references are `<name>.png` in one folder with
/// `looks.json` beside them, the stamp of the tree they were drawn from; a plain check never writes one.
public struct LookRun {
    /// What `looks.json` records: the commit the references were drawn from, whether the tree had changes, when, and
    /// each reference's size by name.
    public struct Stamp: Codable, Equatable {
        public struct Size: Codable, Equatable {
            public var width: Int
            public var height: Int
        }

        public var commit: String
        public var dirty: Bool
        public var date: String
        public var sizes: [String: Size]

        /// `drawn from <sha>[ (dirty)]`, as every run prints it.
        public var drawnFrom: String { "drawn from \(commit)\(dirty ? " (dirty)" : "")" }
    }

    /// The stamp's file in the references folder.
    public static let stampFile = "looks.json"

    public let set: LookSet
    public let references: URL
    public let tolerance: LookTolerance

    public init(set: LookSet, references: URL, tolerance: LookTolerance = .standard) {
        self.set = set
        self.references = references.standardizedFileURL
        self.tolerance = tolerance
    }

    /// The looks `only` names, in the set's order, or every look where it names none; a name that is no look is refused
    /// before anything is drawn.
    public func selected(_ only: [String]) throws -> [LookEntry] {
        if let unknown = only.first(where: { set.look(named: $0) == nil }) {
            throw LivenError("no look `\(unknown)` in \(set.url.path) (`liven looks --list` names them)")
        }
        return only.isEmpty ? set.looks : set.looks.filter { only.contains($0.name) }
    }

    /// The stamp in the references folder, nil where there is none.
    public func stamp() -> Stamp? {
        guard let data = try? Data(contentsOf: references.appendingPathComponent(Self.stampFile)) else { return nil }
        return try? JSONDecoder().decode(Stamp.self, from: data)
    }

    /// Draws each look `only` names, or every look, and compares it with its reference, calling `emit` with each line as
    /// it is known: the stamp first, a line a look as it finishes, each stale reference, the summary and, where a look
    /// failed, where its pictures are. A failing look's pictures, `<name>.reference.png`, `<name>.now.png` and
    /// `<name>.diff.png` as far as they exist, are written into `out`. Gives the exit status: 0 when nothing failed, 1
    /// otherwise, and 1 with no references to check against.
    public func check(only: [String] = [], out: URL, sheets: URL? = nil, emit: (String) -> Void) throws -> Int32 {
        let looks = try selected(only)
        guard let stamp = stamp() else {
            emit("no references at \(references.path): draw them with ./check-looks --accept from a tree whose looks are right")
            return 1
        }
        emit("references: \(references.path), \(stamp.drawnFrom) on \(stamp.date)")
        var failed = 0
        for look in looks {
            if let line = try checkOne(look, out: out, sheets: sheets) {
                failed += 1
                emit(line)
            } else {
                emit("pass \(look.name)")
            }
        }
        for name in stale() { emit("stale \(name)") }
        emit("\(looks.count) looks, \(failed) differ")
        // A look that is broken draws nothing, so only a failure that wrote its pictures points at them.
        if failed > 0, FileManager.default.fileExists(atPath: out.path) { emit("the pictures are in \(out.path)") }
        return failed == 0 ? 0 : 1
    }

    /// The `FAIL` line of a look that fails, its pictures written into `out`, or nil where it passes.
    func checkOne(_ look: LookEntry, out: URL, sheets: URL? = nil) throws -> String? {
        let name = look.name
        let now: CGImage
        do {
            now = try Self.throughPNG(look.draw())
        } catch {
            return "FAIL \(name) broken: \(error)"
        }
        let file = references.appendingPathComponent("\(name).png")
        guard FileManager.default.fileExists(atPath: file.path) else {
            try write(now, to: out, name, "now")
            return "FAIL \(name) missing: no reference"
        }
        let referenceImage = try Self.read(file)
        let reference = try LookBitmap(referenceImage)
        let drawn = try LookBitmap(now)
        if let sheets {
            let diff = reference.width == drawn.width && reference.height == drawn.height ? LookComparison.diffPicture(reference, drawn, tolerance: tolerance).image : nil
            try FileManager.default.createDirectory(at: sheets, withIntermediateDirectories: true)
            try writePNG(try Self.sheet([referenceImage, now] + (diff.map { [$0] } ?? [])), to: sheets.appendingPathComponent("\(name).png"))
        }
        switch LookComparison.compare(reference, drawn, tolerance: tolerance) {
        case .identical, .within:
            return nil
        case let .sized(r, n):
            try write(referenceImage, to: out, name, "reference")
            try write(now, to: out, name, "now")
            return "FAIL \(name) size: drew \(n.width)×\(n.height) where the reference is \(r.width)×\(r.height)"
        case let .visible(off, tiles, box):
            try write(referenceImage, to: out, name, "reference")
            try write(now, to: out, name, "now")
            try write(LookComparison.diffPicture(reference, drawn, tolerance: tolerance).image, to: out, name, "diff")
            return "FAIL \(name) visible: \(tiles) tiles, \(off) pixels off, in \(Int(box.minX)),\(Int(box.minY)) \(Int(box.width))×\(Int(box.height))"
        }
    }

    /// The references no look of the set names, by name.
    public func stale() -> [String] {
        let names = Set(set.looks.map(\.name))
        let files = (try? FileManager.default.contentsOfDirectory(atPath: references.path)) ?? []
        return files.filter { $0.hasSuffix(".png") }.map { String($0.dropLast(4)) }.filter { !names.contains($0) }.sorted()
    }

    /// Draws each look `only` names, or every look, and writes it as its reference, then rewrites `looks.json`: the
    /// stamp of the tree the set is in and each size, the sizes of looks not drawn kept where `only` names some. A look
    /// that is broken is not written. Calls `emit` with `accepted <name> <w>×<h>` a look and the stamp last; gives 0, or
    /// 1 where a look was broken.
    public func accept(only: [String] = [], emit: (String) -> Void) throws -> Int32 {
        let looks = try selected(only)
        try FileManager.default.createDirectory(at: references, withIntermediateDirectories: true)
        var sizes = only.isEmpty ? [:] : (stamp()?.sizes ?? [:])
        var broken = 0
        for look in looks {
            let image: CGImage
            do {
                image = try look.draw()
            } catch {
                broken += 1
                emit("FAIL \(look.name) broken: \(error)")
                continue
            }
            try writePNG(image, to: references.appendingPathComponent("\(look.name).png"))
            sizes[look.name] = Stamp.Size(width: image.width, height: image.height)
            emit("accepted \(look.name) \(image.width)×\(image.height)")
        }
        let (commit, dirty) = Self.tree(of: set.url.deletingLastPathComponent())
        let stamp = Stamp(commit: commit, dirty: dirty, date: ISO8601DateFormatter().string(from: Date()), sizes: sizes)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(stamp).write(to: references.appendingPathComponent(Self.stampFile), options: .atomic)
        emit("references: \(references.path), \(stamp.drawnFrom)")
        return broken == 0 ? 0 : 1
    }

    func write(_ image: CGImage, to out: URL, _ name: String, _ kind: String) throws {
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        try writePNG(image, to: out.appendingPathComponent("\(name).\(kind).png"))
    }

    /// Pictures side by side on one sheet, 16 px between, their tops level: a look's reference, how it draws now and
    /// where the two differ, for looking at.
    static func sheet(_ pictures: [CGImage]) throws -> CGImage {
        let gap = 16
        let width = pictures.reduce(0) { $0 + $1.width } + gap * max(0, pictures.count - 1)
        let height = pictures.map(\.height).max() ?? 0
        guard width > 0, height > 0, let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw LivenError("could not make a \(width) × \(height) sheet")
        }
        ctx.interpolationQuality = .none
        var x = 0
        for picture in pictures {
            ctx.draw(picture, in: CGRect(x: x, y: height - picture.height, width: picture.width, height: picture.height))
            x += picture.width + gap
        }
        guard let image = ctx.makeImage() else { throw LivenError("could not make a \(width) × \(height) sheet") }
        return image
    }

    /// The picture as a PNG of it reads back: a PNG keeps straight alpha, so a partly clear picture is compared as its
    /// reference was written, and an unchanged tree compares identical.
    public static func throughPNG(_ image: CGImage) throws -> CGImage {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data as CFMutableData, "public.png" as CFString, 1, nil) else {
            throw LivenError("cannot write a PNG in memory")
        }
        CGImageDestinationAddImage(dest, image, nil)
        guard CGImageDestinationFinalize(dest),
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let back = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { throw LivenError("cannot read back a PNG written in memory") }
        return back
    }

    static func read(_ file: URL) throws -> CGImage {
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw LivenError("cannot read \(file.path)")
        }
        return image
    }

    /// The commit checked out in `folder`'s tree and whether it has changes, `"unknown"` and false where git cannot say.
    static func tree(of folder: URL) -> (commit: String, dirty: Bool) {
        func git(_ arguments: [String]) -> String? {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
            process.arguments = ["-C", folder.path] + arguments
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
            do { try process.run() } catch { return nil }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return nil }
            return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard let commit = git(["rev-parse", "HEAD"]), !commit.isEmpty else { return ("unknown", false) }
        return (commit, !(git(["status", "--porcelain"]) ?? "").isEmpty)
    }
}

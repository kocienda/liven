import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import ImageFindKit

final class RobotsTests: XCTestCase {
    let bing = """
    User-agent: msnbot-media
    Disallow: /
    Allow: /th?

    User-agent: *
    Disallow: /search
    Disallow: /images/search?
    Allow: /images/search?q=allowed$
    Disallow: /*.pdf$
    """

    func testStarGroupLongestMatchWins() {
        let r = RobotsRules(parsing: bing)
        XCTAssertFalse(r.allows(URL(string: "https://www.bing.com/images/search?q=dog")!))
        XCTAssertFalse(r.allows(URL(string: "https://www.bing.com/search?q=dog")!))
        XCTAssertTrue(r.allows(URL(string: "https://www.bing.com/images/search?q=allowed")!))
        XCTAssertFalse(r.allows(URL(string: "https://www.bing.com/images/search?q=allowed2")!))
        XCTAssertTrue(r.allows(URL(string: "https://www.bing.com/th?id=1")!))
        XCTAssertFalse(r.allows(URL(string: "https://www.bing.com/a/b.pdf")!))
        XCTAssertTrue(r.allows(URL(string: "https://www.bing.com/a/b.pdf?x")!))
        XCTAssertTrue(r.allows(URL(string: "https://www.bing.com/")!))
    }

    func testOwnGroupTakesPrecedence() {
        let r = RobotsRules(parsing: "User-agent: *\nDisallow: /\n\nUser-agent: imagefind\nDisallow: /private\n")
        XCTAssertTrue(r.allows(path: "/photos/a.jpg"))
        XCTAssertFalse(r.allows(path: "/private/a.jpg"))
        let barred = RobotsRules(parsing: "User-agent: imagefind\nDisallow: /\n")
        XCTAssertFalse(barred.allows(path: "/a.jpg"))
    }

    func testEmptyDisallowAndCommentsAndSharedGroups() {
        let r = RobotsRules(parsing: "# hi\nUser-agent: a\nUser-agent: *  # all\nDisallow:\nDisallow: /x # no\n")
        XCTAssertTrue(r.allows(path: "/y"))
        XCTAssertFalse(r.allows(path: "/x/1"))
        XCTAssertTrue(RobotsRules(parsing: "<html>a challenge page</html>").allows(path: "/anything"))
    }
}

final class DomainTests: XCTestCase {
    func testSites() {
        XCTAssertEqual(Domains.site(host: "www.flickr.com"), "flickr.com")
        XCTAssertEqual(Domains.site(host: "live.staticflickr.com"), "staticflickr.com")
        XCTAssertEqual(Domains.site(host: "www.bbc.co.uk"), "bbc.co.uk")
        XCTAssertEqual(Domains.site(host: "example.org"), "example.org")
    }

    func testBlocklist() throws {
        let b = Blocklist(extra: ["Pinterest.com"])
        XCTAssertEqual(b.barring(URL(string: "https://eyewiki.org/Nose")), "eyewiki.org")
        XCTAssertEqual(b.barring(URL(string: "https://www.eyewiki.org/a.jpg")), "eyewiki.org")
        XCTAssertNil(b.barring(URL(string: "https://noteyewiki.org/a.jpg")))
        XCTAssertEqual(b.barring(URL(string: "https://www.shutterstock.com/search/nose")), "shutterstock.com")
        XCTAssertEqual(b.barring(URL(string: "https://i.pinterest.com/a.jpg")), "pinterest.com")
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("imagefind-never-\(UUID()).txt")
        try "# never\nexample.com  # terms\n\n  other.org\n".write(to: file, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: file) }
        XCTAssertEqual(try Blocklist.read(file: file), ["example.com", "other.org"])
    }

    func testUserAgentNamesOnlyTheTool() {
        XCTAssertEqual(Fetcher.userAgent, "Mozilla/5.0 (compatible; imagefind/0.1)")
        XCTAssertFalse(Fetcher.userAgent.contains("Safari"))
        XCTAssertFalse(Fetcher.userAgent.lowercased().contains("liven"))
        XCTAssertFalse(Fetcher.userAgent.contains("@"))
    }
}

/// Pictures made here, so the filters are tested with no network.
enum Make {
    /// A picture of `w` by `h`: a gradient with a bright block at a place `seed` chooses, as `type`.
    static func picture(_ w: Int, _ h: Int, seed: Int = 0, type: UTType = .png, shift: Double = 0) -> Data {
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        for x in stride(from: 0, to: w, by: max(1, w / 64)) {
            let v = (Double(x) / Double(w) + Double(seed) * 0.37 + shift).truncatingRemainder(dividingBy: 1)
            ctx.setFillColor(CGColor(red: v, green: 1 - v, blue: 0.5, alpha: 1))
            ctx.fill(CGRect(x: x, y: 0, width: max(1, w / 64), height: h))
        }
        ctx.setFillColor(CGColor(gray: seed % 2 == 0 ? 1 : 0, alpha: 1))
        let bx = Double((seed * 7919) % 5) / 6 * Double(w)
        ctx.fill(CGRect(x: bx, y: Double(h) / 3, width: Double(w) / 4, height: Double(h) / 3))
        let out = NSMutableData()
        let dest = CGImageDestinationCreateWithData(out, type.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, ctx.makeImage()!, [kCGImageDestinationLossyCompressionQuality: 0.8] as CFDictionary)
        CGImageDestinationFinalize(dest)
        return out as Data
    }
}

final class SelectionTests: XCTestCase {
    func candidate(_ n: Int, site: String = "a.org") -> Candidate {
        Candidate(image: URL(string: "https://img.\(site)/\(n).jpg")!, page: URL(string: "https://www.\(site)/p\(n)")!, source: "test")
    }

    func testInspectReadsTypeAndSize() throws {
        let info = try XCTUnwrap(ImageInfo.inspect(Make.picture(800, 640, type: .jpeg)))
        XCTAssertEqual(info.type, UTType.jpeg.identifier)
        XCTAssertEqual(info.width, 800)
        XCTAssertEqual(info.height, 640)
        XCTAssertEqual(info.shortSide, 640)
        XCTAssertNil(ImageInfo.inspect(Data("<html>not a picture</html>".utf8)))
    }

    func testFilters() throws {
        var s = Selector(policy: Policy(minShortSide: 600, perDomain: 2))
        let a = try XCTUnwrap(ImageInfo.inspect(Make.picture(900, 700, seed: 1)))
        XCTAssertEqual(s.judge(candidate(1), a), .keep(1))
        // The same bytes again.
        XCTAssertEqual(s.judge(candidate(2, site: "b.org"), a), .duplicate(of: 1))
        // The same picture smaller and as JPEG: other bytes, the same look.
        let resized = try XCTUnwrap(ImageInfo.inspect(Make.picture(1800, 1400, seed: 1, type: .jpeg)))
        XCTAssertNotEqual(resized.sha256, a.sha256)
        XCTAssertEqual(s.judge(candidate(3, site: "c.org"), resized), .nearDuplicate(of: 1))
        // Too small on its short side.
        let small = try XCTUnwrap(ImageInfo.inspect(Make.picture(1200, 500, seed: 2)))
        XCTAssertEqual(s.judge(candidate(4), small), .small(1200, 500))
        // A different picture is kept, and then the site is full.
        let b = try XCTUnwrap(ImageInfo.inspect(Make.picture(900, 700, seed: 2)))
        let c = try XCTUnwrap(ImageInfo.inspect(Make.picture(900, 700, seed: 3)))
        XCTAssertGreaterThan(ImageInfo.distance(a.dhash, b.dhash), 8)
        XCTAssertEqual(s.judge(candidate(5), b), .keep(2))
        XCTAssertFalse(s.room(for: "a.org"))
        XCTAssertEqual(s.judge(candidate(6), c), .domainCap("a.org"))
        XCTAssertEqual(s.judge(candidate(7, site: "d.org"), c), .keep(3))
        // Not a photograph's type.
        let gif = try XCTUnwrap(ImageInfo.inspect(Make.picture(900, 700, seed: 4, type: .gif)))
        XCTAssertEqual(s.judge(candidate(8, site: "e.org"), gif), .notPhoto(UTType.gif.identifier))
    }

    func testPendingCountsAgainstTheCap() {
        let s = Selector(policy: Policy(perDomain: 3))
        XCTAssertTrue(s.room(for: "a.org", pending: 2))
        XCTAssertFalse(s.room(for: "a.org", pending: 3))
    }

    func testTIFFIsWrittenAsJPEG() throws {
        let tiff = Make.picture(700, 700, seed: 5, type: .tiff)
        let info = try XCTUnwrap(ImageInfo.inspect(tiff))
        XCTAssertTrue(info.isPhotoType)
        XCTAssertEqual(info.fileExtension, "jpg")
        let written = try XCTUnwrap(ImageInfo.bytesToWrite(tiff, info: info))
        XCTAssertEqual(ImageInfo.inspect(written)?.type, UTType.jpeg.identifier)
    }
}

final class OutputTests: XCTestCase {
    func kept(_ n: Int, site: String, page: Bool = true) throws -> Kept {
        let info = try XCTUnwrap(ImageInfo.inspect(Make.picture(800, 600, seed: n)))
        let c = Candidate(image: URL(string: "https://img.\(site)/\(n).png")!, page: page ? URL(string: "https://www.\(site)/p")! : nil, source: "web")
        return Kept(number: n, candidate: c, info: info, site: site)
    }

    func testManifestLinesAndJSON() throws {
        let k = [try kept(1, site: "a.org"), try kept(2, site: "b.org", page: false)]
        let m = Manifest(query: "dog nose", pages: [], userAgent: Fetcher.userAgent, kept: k, files: ["01.png", "02.png"],
                         sources: [SourceReport(name: "web", candidates: 7, note: "ok")], tally: ["kept": 2],
                         droppedHosts: ["x.org": "rate-limited (HTTP 429)"], date: Date(timeIntervalSince1970: 1_800_000_000))
        let md = m.markdown()
        XCTAssertTrue(md.contains("- `01.png` — https://img.a.org/1.png — page: https://www.a.org/p — a.org — 800×600\n"))
        XCTAssertTrue(md.contains("- `02.png` — https://img.b.org/2.png — page: none — b.org — 800×600\n"))
        XCTAssertTrue(md.contains("## Images (2 from 2 domains)"))
        XCTAssertTrue(md.contains("- web: 7 candidates — ok"))
        XCTAssertTrue(md.contains("- x.org: rate-limited (HTTP 429)"))
        let back = try JSONDecoder().decode(Manifest.self, from: m.json())
        XCTAssertEqual(back, m)
        XCTAssertEqual(back.images[0].page, "https://www.a.org/p")
        XCTAssertNil(back.images[1].page)
    }

    func testFileNames() {
        XCTAssertEqual(Manifest.fileName(3, of: 20, ext: "jpg"), "03.jpg")
        XCTAssertEqual(Manifest.fileName(12, of: 150, ext: "png"), "012.png")
        XCTAssertTrue(Search.isOurs("07.webp"))
        XCTAssertTrue(Search.isOurs("contact.png"))
        XCTAssertFalse(Search.isOurs("notes.md"))
        XCTAssertFalse(Search.isOurs("a7.jpg"))
    }

    func testContactSheetTilesInAGrid() throws {
        let pictures = (1...7).map { (number: $0, data: Make.picture(900, 600, seed: $0)) }
        let png = try XCTUnwrap(ContactSheet.png(of: pictures, columns: 5, cell: 100))
        let info = try XCTUnwrap(ImageInfo.inspect(png))
        XCTAssertEqual(info.type, UTType.png.identifier)
        XCTAssertEqual(info.width, 5 * 100 + 6 * 8)
        XCTAssertEqual(info.height, 2 * 100 + 3 * 8)
        XCTAssertNil(ContactSheet.png(of: []))
    }
}

final class InterleaveTests: XCTestCase {
    func c(_ s: String, page: String = "https://p.org/x") -> Candidate {
        Candidate(image: URL(string: s)!, page: URL(string: page)!, source: "t")
    }

    func testTakesOneFromEachLaneInTurnAndDropsRepeats() {
        let search = Search(options: Search.Options(query: "q", out: URL(fileURLWithPath: "/nonexistent")), environment: [:])
        var tally: [String: Int] = [:]
        let lanes: [[[Candidate]]] = [
            [[c("https://a.org/1.jpg"), c("https://a.org/2.jpg?w=10"), c("https://a.org/2.jpg?w=99")]],
            [[c("https://b.org/img.php?id=1"), c("https://b.org/img.php?id=2")],
             [c("https://eyewiki.org/n.jpg"), c("https://c.org/n.jpg", page: "https://eyewiki.org/Nose")]],
        ]
        let out = search.interleave(lanes, tally: &tally).map(\.image.absoluteString)
        XCTAssertEqual(out, ["https://a.org/1.jpg", "https://b.org/img.php?id=1", "https://a.org/2.jpg?w=10", "https://b.org/img.php?id=2"])
        XCTAssertEqual(tally["same file at another address"], 1)
        XCTAssertEqual(tally["on the never-use list"], 2)
    }

    func testAProxiedImageIsBarredOnlyByTermsOrTheUser() {
        var options = Search.Options(query: "q", out: URL(fileURLWithPath: "/nonexistent"))
        options.exclude = ["mine.org"]
        let search = Search(options: options, environment: [:])
        var tally: [String: Int] = [:]
        let lanes: [[[Candidate]]] = [[[
            c("https://p.kagi.com/proxy/a.jpg?c=1", page: "https://www.shutterstock.com/image/1"),
            c("https://p.kagi.com/proxy/b.jpg?c=2", page: "https://eyewiki.org/Nose"),
            c("https://p.kagi.com/proxy/c.jpg?c=3", page: "https://mine.org/x"),
            c("https://www.shutterstock.com/d.jpg"),
        ]]]
        let out = search.interleave(lanes, tally: &tally).map(\.image.absoluteString)
        XCTAssertEqual(out, ["https://p.kagi.com/proxy/a.jpg?c=1"])
        XCTAssertEqual(tally["on the never-use list"], 3)
    }

    func testLibraryOfCongressAndTheWebAreAskedOnlyByName() {
        let plain = Search(options: Search.Options(query: "q", out: URL(fileURLWithPath: "/nonexistent")), environment: [:])
        XCTAssertFalse(plain.wanted("loc"))
        XCTAssertFalse(plain.wanted("web"))
        XCTAssertTrue(plain.wanted("kagi"))
        var options = Search.Options(query: "q", out: URL(fileURLWithPath: "/nonexistent"))
        options.sources = ["web"]
        XCTAssertTrue(Search(options: options, environment: [:]).wanted("web"))
    }
}

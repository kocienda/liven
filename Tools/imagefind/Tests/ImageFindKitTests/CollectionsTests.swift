import Foundation
import XCTest
@testable import ImageFindKit

final class CollectionsTests: XCTestCase {
    func fixture(_ name: String) throws -> Data {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/" + name, withExtension: nil))
        return try Data(contentsOf: url)
    }
    func text(_ name: String) throws -> String { String(decoding: try fixture(name), as: UTF8.self) }

    func testCommonsCategoryNames() {
        XCTAssertEqual(Collections.commonsCategories(for: "nostril flare anatomy"),
                       ["Nostril flares", "Nostril flare", "Flare anatomies", "Flare anatomy", "Nostrils", "Nostril"])
        XCTAssertEqual(Collections.commonsCategories(for: "human nose from below photograph", most: 4),
                       ["Human noses", "Human nose", "Humans", "Human"])
        XCTAssertEqual(Collections.commonsCategories(for: "dog nose close up profile").first, "Dog noses")
        XCTAssertEqual(Collections.commonsCategoryURL("Nostrils in animals").absoluteString,
                       "https://commons.wikimedia.org/wiki/Category:Nostrils_in_animals")
    }

    func testCommonsFilesTakeTheOriginalOrA1920Rendering() throws {
        let found = Collections.commonsFiles(try text("commons-category.html"))
        XCTAssertGreaterThanOrEqual(found.count, 10)
        let first = try XCTUnwrap(found.first)
        XCTAssertEqual(first.image.absoluteString, "https://upload.wikimedia.org/wikipedia/commons/d/d1/Adult_male_nostril.jpg")
        XCTAssertEqual(first.page?.absoluteString, "https://commons.wikimedia.org/wiki/File:Adult_male_nostril.jpg")
        XCTAssertEqual(first.width, 518)
        XCTAssertEqual(first.height, 280)
        XCTAssertTrue(found.allSatisfy { $0.image.host == "upload.wikimedia.org" && $0.source == "commons" })
        for c in found where (c.width ?? 0) == 1920 {
            XCTAssertTrue(c.image.path.contains("/thumb/") && c.image.lastPathComponent.hasPrefix("1920px-"))
        }
    }

    func testWellcomeAsksIIIFAt1600() throws {
        let found = Collections.wellcome(try fixture("wellcome.json"))
        XCTAssertEqual(found.count, 6)
        XCTAssertEqual(found.first?.image.absoluteString, "https://iiif.wellcomecollection.org/image/A0000690/full/!1600,1600/0/default.jpg")
        XCTAssertEqual(found.first?.page?.absoluteString, "https://wellcomecollection.org/works/xznpa7au")
    }

    func testLibraryOfCongressTakesTheLargestRendering() throws {
        let found = Collections.loc(try fixture("loc.json"))
        let first = try XCTUnwrap(found.first)
        XCTAssertEqual(first.image.absoluteString, "https://tile.loc.gov/storage-services/service/pnp/ppmsca/95900/95979v.jpg")
        XCTAssertEqual(first.page?.absoluteString, "https://www.loc.gov/item/2024631098/")
        XCTAssertEqual(first.width, 1024)
        XCTAssertEqual(first.height, 798)
    }

    func testVecteezyTakesTheLargePreview() throws {
        let found = Collections.vecteezy(try text("vecteezy.html"))
        XCTAssertGreaterThanOrEqual(found.count, 3)
        let first = try XCTUnwrap(found.first)
        XCTAssertTrue(first.image.absoluteString.contains("/large_2x/"))
        XCTAssertEqual(first.page?.host, "www.vecteezy.com")
        XCTAssertTrue(first.page?.path.hasPrefix("/photo/12183882-") ?? false)
        XCTAssertEqual(Collections.vecteezyURL(query: "Dog nose, close up").absoluteString, "https://www.vecteezy.com/free-photos/dog-nose-close-up")
    }

    func testDepositphotosAsksThe950Preview() throws {
        let found = Collections.depositphotos(try text("depositphotos.html"))
        XCTAssertGreaterThanOrEqual(found.count, 3)
        let first = try XCTUnwrap(found.first)
        XCTAssertEqual(first.image.absoluteString, "https://st.depositphotos.com/1621891/1473/i/950/depositphotos_14736869-stock-photo-nose-of-dog.jpg")
        XCTAssertEqual(first.page?.absoluteString, "https://depositphotos.com/photo/nose-of-dog-14736869.html")
        XCTAssertTrue(found.allSatisfy { $0.image.path.contains("/i/950/") })
    }

    func testKagiTakesProxiedImagesAndLeavesOutGenerated() throws {
        let found = Engines.kagi(try fixture("kagi-images.json"))
        XCTAssertEqual(found.map(\.image.host), ["p.kagi.com", "p.kagi.com", "p.kagi.com"])
        XCTAssertEqual(found.map(\.site), ["wikipedia.org", "clevelandclinic.org", "stylecraze.com"])
        XCTAssertEqual(found[1].width, 800)
        XCTAssertEqual(found[1].height, 1660)
        XCTAssertFalse(found.contains { $0.image.path.contains("render") })
    }

    func testKagiSendsTheQueryAsGiven() throws {
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: Engines.kagiBody(query: "nostril flare")) as? [String: String])
        XCTAssertEqual(body, ["query": "nostril flare", "workflow": "images"])
    }

    func testAProxyHostSurvivesAnOriginsRefusal() {
        XCTAssertFalse(Search.dropsHost(.status(403), host: "p.kagi.com"))
        XCTAssertFalse(Search.dropsHost(.timeout, host: "p.kagi.com"))
        XCTAssertTrue(Search.dropsHost(.status(429), host: "p.kagi.com"))
        XCTAssertTrue(Search.dropsHost(.status(403), host: "example.com"))
    }

    func testSecretsFile() {
        let parsed = Secrets.parse("# keys\nKAGI_API_KEY=abc=def\nexport B = \"two words\"\n\nnot a line\n")
        XCTAssertEqual(parsed, ["KAGI_API_KEY": "abc=def", "B": "two words"])
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("imagefind-secrets-\(UUID().uuidString)")
        let inner = dir.appendingPathComponent("a/b")
        try? FileManager.default.createDirectory(at: inner, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        try? Data("K=file\nJ=file\n".utf8).write(to: dir.appendingPathComponent(".secrets"))
        let env = Secrets.environment(["J": "env"], from: inner)
        XCTAssertEqual(env["K"], "file")
        XCTAssertEqual(env["J"], "env")
    }

    func testPacedRobots() {
        let iiif = RobotsRules(parsing: "User-agent: *\nDisallow: # allow all\nRequest-rate: 1/30s\n")
        XCTAssertTrue(iiif.paced)
        XCTAssertTrue(iiif.allows(path: "/image/A/full/max/0/default.jpg"))
        XCTAssertFalse(RobotsRules(parsing: "User-agent: *\nDisallow: /x\n").paced)
        XCTAssertFalse(RobotsRules(parsing: "User-agent: other\nCrawl-delay: 10\n\nUser-agent: *\nDisallow:\n").paced)
    }
}

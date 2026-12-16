import Foundation
import XCTest
@testable import ImageFindKit

final class ParserTests: XCTestCase {
    func fixture(_ name: String) throws -> Data {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/" + name, withExtension: nil))
        return try Data(contentsOf: url)
    }
    func text(_ name: String) throws -> String { String(decoding: try fixture(name), as: UTF8.self) }

    func testDuckDuckGoWebGivesResultPages() throws {
        let links = Engines.duckDuckGoWeb(try text("duckduckgo-web.html"))
        XCTAssertEqual(links.count, 10)
        XCTAssertEqual(links.first?.absoluteString, "https://www.gettyimages.com/photos/dog-nose-close-up")
        XCTAssertFalse(links.contains { ($0.host ?? "").hasSuffix("duckduckgo.com") })
    }

    func testDuckDuckGoRedirectLinksAreUnwrapped() {
        let html = #"<a class="result__a" href="//duckduckgo.com/l/?uddg=https%3A%2F%2Fexample.com%2Fnose%3Fa%3D1&amp;rut=x">x</a>"#
        XCTAssertEqual(Engines.duckDuckGoWeb(html).first?.absoluteString, "https://example.com/nose?a=1")
    }

    func testKeyedAPIs() throws {
        let brave = Data(#"{"results":[{"url":"https://p.example/page","properties":{"url":"https://i.example/a.jpg","width":1600,"height":1200}}]}"#.utf8)
        XCTAssertEqual(Engines.braveAPI(brave).first?.page?.absoluteString, "https://p.example/page")
        XCTAssertEqual(Engines.braveAPI(brave).first?.width, 1600)
        let google = Data(#"{"items":[{"link":"https://i.example/b.png","image":{"contextLink":"https://p.example/b","width":900,"height":700}}]}"#.utf8)
        XCTAssertEqual(Engines.googleCSE(google).first?.image.absoluteString, "https://i.example/b.png")
        XCTAssertEqual(Engines.googleCSE(google).first?.page?.absoluteString, "https://p.example/b")
    }

    func testPageImagesInOrderWithoutFurniture() throws {
        let page = URL(string: "https://www.example.org/dogs/rhinarium.html")!
        let found = PageImages.extract(html: try text("page.html"), page: page).map(\.image.absoluteString)
        XCTAssertEqual(found, [
            "https://cdn.example.org/photos/rhinarium-hero.jpg",
            "https://www.example.org/photos/rhinarium-card.jpg",
            "https://www.example.org/full/nostril-side.jpeg",
            "https://www.example.org/thumbs/nostril-side.jpeg",
            "https://www.example.org/img/nose-1200.webp",
            "https://www.example.org/img/nose-480.webp",
            "https://www.example.org/dogs/lazy/nose-below.jpg",
            "https://www.example.org/dogs/photo&size=large.jpg",
            "https://images.example.net/a.jpg?w=1800",
        ])
        XCTAssertTrue(PageImages.extract(html: try text("page.html"), page: page).allSatisfy { $0.page == page })
    }

    func testSrcsetDescriptors() {
        let s = HTML.srcset("a.jpg 1x, https://x/b.jpg?w=1,2 2x,c.jpg")
        XCTAssertEqual(s.map(\.url), ["a.jpg", "https://x/b.jpg?w=1,2", "c.jpg"])
        XCTAssertEqual(s.map(\.size), [1000, 2000, 0])
    }

    func testEntitiesAndEscapes() {
        XCTAssertEqual(HTML.decodeEntities("a &amp; b &quot;c&quot; &#39;d&#x27; &bogus; &"), "a & b \"c\" 'd' &bogus; &")
        XCTAssertEqual(HTML.unescapeJS(#"https://x.org\/a\"b"#), "https://x.org/a\"b")
    }
}

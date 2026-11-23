import AppKit
@testable import Underling
import XCTest

/// The completion panel's previews: asked of the provider once per section, name and size, so one name under two
/// sections, as a move and a behavior may share one, draws a preview each.
final class PreviewCacheTests: XCTestCase {
    private final class Counting: UnderlingCompletionProvider {
        let trigger: Character = "!"
        let sections = ["Emphasis", "Behaviors"]
        var asked: [String] = []
        let lock = NSLock()
        func items() -> [UnderlingCompletionItem] {
            sections.map { UnderlingCompletionItem(name: "wiggle", detail: "", section: $0) }
        }
        func knows(_ name: String) -> Bool { name == "wiggle" }
        func previewFrames(for item: UnderlingCompletionItem, side: CGFloat, scale: CGFloat) -> [CGImage] {
            lock.lock()
            asked.append(item.section)
            lock.unlock()
            return []
        }
    }

    func testOneNameUnderTwoSectionsIsAskedForOnceEach() {
        let provider = Counting()
        let cache = UnderlingPreviewCache()
        let ready = expectation(description: "both drawn")
        ready.expectedFulfillmentCount = 2
        for item in provider.items() {
            XCTAssertNil(cache.frames(for: item, side: 32, scale: 2, provider: provider) { ready.fulfill() })
        }
        wait(for: [ready], timeout: 5)
        // Asked again, each is kept, and neither is drawn a second time.
        for item in provider.items() {
            XCTAssertNotNil(cache.frames(for: item, side: 32, scale: 2, provider: provider) {})
        }
        XCTAssertEqual(provider.asked.sorted(), ["Behaviors", "Emphasis"])
    }
}

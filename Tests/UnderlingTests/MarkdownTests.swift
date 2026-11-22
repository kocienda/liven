import AppKit
@testable import Underling
import XCTest

final class MarkdownTests: XCTestCase {
    /// A reply of the kind Liven's AI writes, with every block Underling draws.
    private let reply = """
    ## What changed

    I made the **title** bigger and moved the `subtitle` down. The [docs](https://example.com) say why.

    - The title is now 72 pt.
    - The subtitle sits 40 pt under it.
      - nested item
    1. First
    2. Second

    > A quote that runs
    > over two lines.

    | Shape | Size | Note |
    |-------|-----:|:----:|
    | title | 72 | bigger |
    | subtitle | 28 | moved |

    ```toml
    [[shape]]
    kind = "text"
    size = 72
    ```

    ---

    That is all.
    """

    func testAReplySplitsIntoItsBlocks() {
        let blocks = UnderlingMarkdown.blocks(reply)
        XCTAssertEqual(blocks.map(\.kind), [
            .heading(2), .paragraph, .list(ordered: false), .list(ordered: true), .quote, .table,
            .code(language: "toml"), .rule, .paragraph,
        ])
        XCTAssertEqual(blocks[0].plain, "What changed")
        XCTAssertEqual(UnderlingMarkdown.code(blocks[6]), "[[shape]]\nkind = \"text\"\nsize = 72")
        XCTAssertEqual(blocks[8].plain, "That is all.")
    }

    func testAListsLinesCarryTheirMarkersAndDepths() {
        let blocks = UnderlingMarkdown.blocks(reply)
        let bullets = UnderlingMarkdown.lines(blocks[2])
        XCTAssertEqual(bullets.map(\.marker), ["\u{2022}", "\u{2022}", "\u{25E6}"])
        XCTAssertEqual(bullets.map(\.depth), [1, 1, 2])
        XCTAssertEqual(bullets.map { String($0.content.characters) },
                       ["The title is now 72 pt.", "The subtitle sits 40 pt under it.", "nested item"])
        XCTAssertEqual(UnderlingMarkdown.lines(blocks[3]).map(\.marker), ["1.", "2."])
        let quote = UnderlingMarkdown.lines(blocks[4])
        XCTAssertTrue(quote.allSatisfy(\.quoted))
        XCTAssertEqual(UnderlingMarkdown.lines(blocks[0]).first?.heading, 2)
    }

    func testATablesCellsAndAlignmentsAreRead() {
        let table = UnderlingMarkdown.table(UnderlingMarkdown.blocks(reply)[5])
        XCTAssertEqual(table.alignments, [.leading, .trailing, .center])
        XCTAssertEqual(table.header.map { String($0.characters) }, ["Shape", "Size", "Note"])
        XCTAssertEqual(table.rows.map { $0.map { String($0.characters) } },
                       [["title", "72", "bigger"], ["subtitle", "28", "moved"]])
        XCTAssertEqual(table.columns, 3)
    }

    func testInlineMarksBecomeFacesColoursAndLinks() {
        let tokens = UnderlingTokens.standard
        let text = UnderlingMarkdownStyle.attributed(UnderlingMarkdown.blocks(reply)[1], tokens: tokens)
        let string = text.string as NSString
        XCTAssertFalse(text.string.contains("**"))
        let bold = text.attribute(.font, at: string.range(of: "title").location, effectiveRange: nil) as? NSFont
        XCTAssertTrue(bold?.fontDescriptor.symbolicTraits.contains(.bold) ?? false)
        let code = text.attribute(.font, at: string.range(of: "subtitle").location, effectiveRange: nil) as? NSFont
        XCTAssertTrue(code?.fontDescriptor.symbolicTraits.contains(.monoSpace) ?? false)
        let link = text.attribute(.link, at: string.range(of: "docs").location, effectiveRange: nil) as? URL
        XCTAssertEqual(link, URL(string: "https://example.com"))
    }

    /// The streaming finding, held: cut anywhere, the reply parses, and every block but the last two reads as it does
    /// in the whole reply. The one before the last may still take in the line being written after it, as a table
    /// takes its next row.
    func testAReplyCutAnywhereKeepsItsClosedBlocks() {
        let whole = UnderlingMarkdown.blocks(reply)
        let characters = Array(reply)
        for cut in 1...characters.count {
            let blocks = UnderlingMarkdown.blocks(String(characters[0..<cut]))
            for index in blocks.indices.dropLast(2) {
                XCTAssertEqual(blocks[index], whole[index], "cut at \(cut), block \(index)")
            }
        }
    }

    func testATableTakesBackARowBegunAfterIt() {
        let row = reply.range(of: "| subtitle")!.lowerBound
        let begun = UnderlingMarkdown.blocks(String(reply[...row]))
        XCTAssertEqual(begun.suffix(2).map(\.kind), [.table, .paragraph])
        XCTAssertEqual(UnderlingMarkdown.table(begun[begun.count - 2]).rows.count, 1)
        let more = UnderlingMarkdown.blocks(String(reply[..<reply.index(row, offsetBy: 4)]))
        XCTAssertEqual(more.last?.kind, .table)
        XCTAssertEqual(UnderlingMarkdown.table(more[more.count - 1]).rows.count, 2)
    }

    func testCutsMidTableAndMidFenceReadAsTheyShould() {
        func last(_ marker: String) -> MarkdownBlock? {
            let end = reply.range(of: marker)!.upperBound
            return UnderlingMarkdown.blocks(String(reply[..<end])).last
        }
        XCTAssertEqual(last("| Shape | Size")?.kind, .paragraph)
        XCTAssertEqual(last("| title | 7")?.kind, .table)
        let fence = last("kind = \"te")
        XCTAssertEqual(fence?.kind, .code(language: "toml"))
        XCTAssertEqual(fence.map(UnderlingMarkdown.code), "[[shape]]\nkind = \"te")
    }

    func testOnlyTheBlocksThatMovedAreBuiltAgain() {
        let before = UnderlingMarkdown.blocks("# Title\n\nOne paragraph.\n\nAnd a sec")
        let after = UnderlingMarkdown.blocks("# Title\n\nOne paragraph.\n\nAnd a second.\n\n- an item")
        XCTAssertEqual(UnderlingMarkdown.changed(from: before, to: after), [2, 3])
        XCTAssertEqual(UnderlingMarkdown.changed(from: after, to: after), [])
        XCTAssertEqual(UnderlingMarkdown.changed(from: [], to: before), [0, 1, 2])
        XCTAssertEqual(UnderlingMarkdown.changed(from: after, to: before), [2])
    }

    func testTheGateLetsARebuildRunAtMostOnceAFrame() {
        var gate = FrameGate(interval: 1.0 / 60.0)
        let now = Date(timeIntervalSinceReferenceDate: 0)
        XCTAssertEqual(gate.delay(at: now), 0)
        gate.ran(at: now)
        XCTAssertEqual(gate.delay(at: now.addingTimeInterval(0.004)), 1.0 / 60.0 - 0.004, accuracy: 1e-9)
        XCTAssertEqual(gate.delay(at: now.addingTimeInterval(0.02)), 0)
    }

    func testTheViewKeepsTheViewsOfBlocksThatDidNotChange() {
        let view = UnderlingMarkdownView()
        view.setText("# Title\n\nOne paragraph.\n\nAnd a sec")
        view.flush()
        XCTAssertEqual(view.blockViews.count, 3)
        let kept = view.blockViews[0...1].map(ObjectIdentifier.init)
        let grown = view.blockViews[2]
        view.setText("# Title\n\nOne paragraph.\n\nAnd a second.\n\n```swift\nlet x = 1\n```")
        view.flush()
        XCTAssertEqual(view.blockViews.count, 4)
        XCTAssertEqual(view.blockViews[0...1].map(ObjectIdentifier.init), kept)
        XCTAssertFalse(view.blockViews[2] === grown)
        XCTAssertEqual((view.blockViews[3] as? CodeBlockView)?.code, "let x = 1")
        view.setText("# Title")
        view.flush()
        XCTAssertEqual(view.blockViews.count, 1)
    }

    func testEveryBlockOfAReplyGetsItsView() {
        let view = UnderlingMarkdownView()
        view.setText(reply)
        view.flush()
        XCTAssertEqual(view.blockViews.count, 9)
        XCTAssertTrue(view.blockViews[4] is QuoteView)
        XCTAssertTrue(view.blockViews[5] is TableBlockView)
        XCTAssertTrue(view.blockViews[6] is CodeBlockView)
        XCTAssertEqual((view.blockViews[7] as? NSBox)?.boxType, .separator)
        // Laid out at a sidebar's width, the reply stands taller than one line.
        let host = NSView(frame: NSRect(x: 0, y: 0, width: 320, height: 2000))
        host.addSubview(view)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            view.widthAnchor.constraint(equalToConstant: 320),
            view.topAnchor.constraint(equalTo: host.topAnchor),
        ])
        host.layoutSubtreeIfNeeded()
        XCTAssertGreaterThan(view.fittingSize.height, 200)
    }
}

import Underling
import XCTest

/// Find and replace over a text, with no window.
final class FindTests: XCTestCase {
    private func find(_ pattern: String, caseSensitive: Bool = false, wholeWord: Bool = false,
                      regex: Bool = false) -> UnderlingFind {
        UnderlingFind(pattern, options: .init(caseSensitive: caseSensitive, wholeWord: wholeWord, regex: regex))
    }

    private func r(_ location: Int, _ length: Int) -> NSRange { NSRange(location: location, length: length) }

    private func applied(_ text: String, _ edit: UnderlingFind.Edit?) -> String? {
        guard let edit else { return nil }
        return (text as NSString).replacingCharacters(in: edit.range, with: edit.replacement)
    }

    // MARK: Matching

    func testCaseAndWholeWord() {
        XCTAssertEqual(find("cat").matches(in: "Cat cat CAT").ranges.count, 3)
        XCTAssertEqual(find("cat", caseSensitive: true).matches(in: "Cat cat CAT").ranges, [r(4, 3)])
        XCTAssertEqual(find("c.t", regex: true).matches(in: "Cat cat CAT").ranges.count, 3)
        // A whole word stands clear of letters, digits and underscores at both ends.
        XCTAssertEqual(find("cat", wholeWord: true).matches(in: "cat concat cat_s cat.").ranges, [r(0, 3), r(17, 3)])
    }

    func testAPatternThatIsNotValidIsReportedNotThrown() {
        let broken = find("(", regex: true)
        XCTAssertNotNil(broken.problem)
        XCTAssertFalse(broken.isActive)
        XCTAssertEqual(broken.info(in: "((", selection: r(0, 0)), .none)
        XCTAssertNil(broken.replacingAll(in: "((", selection: r(0, 0), with: "x"))
        // An empty pattern is no search, and no problem either.
        XCTAssertNil(find("").problem)
        XCTAssertFalse(find("").isActive)
        // A literal "(" is fine.
        XCTAssertEqual(find("(").matches(in: "((").ranges.count, 2)
    }

    func testAMatchOfNoLengthIsNoMatch() {
        XCTAssertEqual(find("x*", regex: true).matches(in: "axxb").ranges, [r(1, 2)])
    }

    // MARK: The count

    func testTheCountAndTheCurrentMatch() {
        let text = "x1 x2 x3"
        XCTAssertEqual(find("x").info(in: text, selection: r(3, 1)), .init(count: 3, current: 1, capped: false))
        XCTAssertEqual(find("x").info(in: text, selection: r(4, 0)), .init(count: 3, current: nil, capped: false))
    }

    func testTheCountIsCappedButTheOrdinalIsNot() {
        let text = String(repeating: "a ", count: UnderlingFind.countLimit + 2)
        let last = r(2 * (UnderlingFind.countLimit + 1), 1)
        XCTAssertEqual(find("a").info(in: text, selection: last),
                       .init(count: UnderlingFind.countLimit, current: UnderlingFind.countLimit + 1, capped: true))
        XCTAssertEqual(find("a").info(in: text, selection: r(0, 1)),
                       .init(count: UnderlingFind.countLimit, current: 0, capped: true))
        XCTAssertTrue(find("a").matches(in: text).capped)
    }

    // MARK: Moving

    func testNextAndPreviousWrap() {
        let text = "x1 x2 x3"
        let x = find("x")
        XCTAssertEqual(x.next(in: text, after: r(3, 1)), r(6, 1))
        XCTAssertEqual(x.next(in: text, after: r(4, 0)), r(6, 1))
        XCTAssertEqual(x.next(in: text, after: r(6, 1)), r(0, 1))
        XCTAssertEqual(x.previous(in: text, before: r(3, 1)), r(0, 1))
        XCTAssertEqual(x.previous(in: text, before: r(4, 0)), r(3, 1))
        XCTAssertEqual(x.previous(in: text, before: r(0, 1)), r(6, 1))
        XCTAssertNil(find("y").next(in: text, after: r(0, 0)))
    }

    func testTheLandingIsAtOrAfterTheAnchor() {
        let text = "x1 x2 x3"
        XCTAssertEqual(find("x").landing(in: text, anchor: 3), r(3, 1))
        XCTAssertEqual(find("x").landing(in: text, anchor: 4), r(6, 1))
        XCTAssertEqual(find("x").landing(in: text, anchor: 7), r(0, 1))
    }

    // MARK: Replacing

    func testReplaceAlwaysReplacesAndSelectsTheNext() {
        let text = "one two one two"
        // The selected match is replaced and the next selected.
        let first = find("one").replacing(in: text, selection: r(0, 3), with: "1")
        XCTAssertEqual(applied(text, first), "1 two one two")
        XCTAssertEqual(first?.selection, r(6, 3))
        // A selection that is not a match: the next one is replaced, and the match after wraps.
        let second = find("one").replacing(in: text, selection: r(4, 0), with: "1")
        XCTAssertEqual(applied(text, second), "one two 1 two")
        XCTAssertEqual(second?.selection, r(0, 3))
        // The last one leaves a caret after the replacement.
        let last = find("one").replacing(in: "a one", selection: r(2, 3), with: "1")
        XCTAssertEqual(applied("a one", last), "a 1")
        XCTAssertEqual(last?.selection, r(3, 0))
        XCTAssertNil(find("zzz").replacing(in: text, selection: r(0, 0), with: "1"))
    }

    func testReplaceAllIsOneEdit() {
        let text = "a-b c-d"
        let edit = find("(\\w)-(\\w)", regex: true).replacingAll(in: text, selection: r(7, 0), with: "$2+$1")
        XCTAssertEqual(applied(text, edit), "b+a d+c")
        XCTAssertEqual(edit?.range, r(0, 7))
        XCTAssertEqual(edit?.selection, r(7, 0))
        XCTAssertNil(find("q").replacingAll(in: text, selection: r(0, 0), with: "x"))
    }

    func testReplacementTemplates() {
        XCTAssertEqual(applied("abc", find("b", regex: true).replacingAll(in: "abc", selection: r(0, 0), with: "[$&]$$$0")),
                       "a[b]$$0c")
        // Escapes are unquoted in both modes; a literal replacement takes `$1` as written.
        XCTAssertEqual(applied("a b", find(" ").replacingAll(in: "a b", selection: r(0, 0), with: "\\n")), "a\nb")
        XCTAssertEqual(applied("a b", find(" ").replacingAll(in: "a b", selection: r(0, 0), with: "$1\\t")), "a$1\tb")
    }

    func testOptionsAreAValueThatKeeps() throws {
        let options = UnderlingFind.Options(caseSensitive: true, wholeWord: false, regex: true)
        let data = try JSONEncoder().encode(options)
        XCTAssertEqual(try JSONDecoder().decode(UnderlingFind.Options.self, from: data), options)
    }
}

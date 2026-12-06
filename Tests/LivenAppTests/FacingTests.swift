import LivenKit
import XCTest
@testable import LivenAppCore

/// The Face section's listing and edits: each edit writes the fewest keys that say the face, in the words a movie
/// writes them, and what a person or the assistant wrote reads back as the section shows it.
final class FacingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private var url: URL { package.appendingPathComponent("Examples/facing-test.toml") }
    private let use = SceneFile.Address([.key("shape"), .index(0)])

    /// A movie of one Neomod adult, `ann`, whose `[[shape]]` holds `more`.
    private func movie(_ more: String = "", top: String = "") -> String {
        "size = [600, 600]\nend = 2\n\n[style]\nname = \"neomod\"\n\(top)\n[[shape]]\ncast-member = \"adult\"\nid = \"ann\"\nat = [300, 560]\nsize = 480\n\(more)"
    }

    private func read(_ text: String) throws -> (file: SceneFile, face: FaceListing, listing: Facing.Listing) {
        let scene = try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene)
        let file = try SceneFile(text: text)
        let face = try XCTUnwrap(Facing.face(of: "ann", in: scene))
        return (file, face, Facing.listing(face, of: use, in: file))
    }

    /// The text `edit` makes of `text`; the edit made on its own result changes nothing more.
    private func made(_ text: String, _ edit: (FaceListing) -> Edit) throws -> String {
        var (file, face, _) = try read(text)
        try edit(face).make(&file)
        // What was written loads, and the face it draws is the one the file now says.
        _ = try read(file.text)
        return file.text
    }

    private func family(_ key: String, _ listing: Facing.Listing) throws -> Facing.Family {
        try XCTUnwrap(listing.families.first { $0.key == key })
    }

    // MARK: The listing

    func testASpriteWithNoFaceKeysListsItsRest() throws {
        let (_, _, listing) = try read(movie())
        XCTAssertEqual(listing.expression, "rest")
        XCTAssertEqual(listing.expressions.first, "rest")
        XCTAssertEqual(listing.movie, 0)
        XCTAssertEqual(listing.expressions.count, 42)
        XCTAssertEqual(listing.families.map(\.title), ["Eyes", "Lids", "Brows", "Mouth"])
        XCTAssertEqual(try family("mouth", listing).sides.map(\.value), [Facing.Value("smirk")])
        XCTAssertEqual(try family("eyes", listing).sides.map(\.value), [Facing.Value("open")])
        XCTAssertEqual(try family("eyes", listing).sides.map(\.states), [["narrow", "open", "wide"]])
        XCTAssertTrue(try family("lids", listing).linked)
        XCTAssertEqual(try family("lids", listing).sides.map(\.value), [Facing.Value("half"), Facing.Value("half")])
        // Neomod's rest raises one brow, so its brows are apart with no key written.
        XCTAssertFalse(try family("brows", listing).linked)
        XCTAssertEqual(try family("brows", listing).sides.map(\.value.state), ["level", "cocked"])
        XCTAssertEqual(listing.gaze, [0, 0])
        XCTAssertEqual(listing.tilt, 0)
    }

    func testEachSideKnowsItsNeutralAndWhetherAnAmountShowsAnything() throws {
        let (_, _, listing) = try read(movie())
        // Neomod's neutrals: eyes open, lids open, brows level, mouth flat.
        XCTAssertEqual(try family("eyes", listing).sides.map(\.neutral), ["open"])
        XCTAssertEqual(try family("lids", listing).sides.map(\.neutral), ["open", "open"])
        XCTAssertEqual(try family("brows", listing).sides.map(\.neutral), ["level", "level"])
        XCTAssertEqual(try family("mouth", listing).sides.map(\.neutral), ["flat"])
        // An amount blends from the neutral, so it shows nothing on the neutral itself and something on any other.
        XCTAssertEqual(try family("eyes", listing).sides.map(\.blends), [false])
        XCTAssertEqual(try family("brows", listing).sides.map(\.blends), [false, true])
        XCTAssertEqual(try family("mouth", listing).sides.map(\.blends), [true])
    }

    func testWhatAMovieWritesReadsBack() throws {
        let written = "expression = \"smug\"\nface = { brow-left = \"raised\", mouth = { to = \"smile\", amount = 0.4 }, gaze = [1, 0] }\nhead = { tilt = -6 }\n"
        let (_, _, listing) = try read(movie(written))
        XCTAssertEqual(listing.expression, "smug")
        XCTAssertEqual(try family("mouth", listing).sides.map(\.value), [Facing.Value("smile", amount: 0.4)])
        XCTAssertEqual(try family("brows", listing).sides.map(\.value.state), ["raised", "cocked"])
        XCTAssertFalse(try family("brows", listing).linked)
        XCTAssertEqual(listing.gaze, [1, 0])
        XCTAssertEqual(listing.tilt, -6)
    }

    func testTheMoviesOwnExpressionsComeFirst() throws {
        let (_, _, listing) = try read(movie(top: "\n[expression.aghast]\neyes = \"wide\"\nmouth = \"open\"\n"))
        XCTAssertEqual(Array(listing.expressions.prefix(3)), ["rest", "aghast", "adore"])
        XCTAssertEqual(listing.movie, 1)
        XCTAssertEqual(listing.expressions.count, 43)
    }

    func testAMemberListsOnlyThePartsItWears() throws {
        // Tooled, from its preset, read by path: its grandpa wears no mouth under his moustache.
        let text = movie().replacingOccurrences(of: "name = \"neomod\"", with: "name = \"\(TooledPreset.name)\"").replacingOccurrences(of: "\"adult\"", with: "\"grandpa\"")
        let (_, _, listing) = try read(text)
        XCTAssertEqual(listing.families.map(\.key), ["eyes", "lids", "brows"], "he has no mouth under his moustache")
        XCTAssertTrue(try family("brows", listing).sides[0].states.contains("own"))
    }

    // MARK: Choosing an expression

    func testChoosingAnExpressionWritesItAndRestTakesItOut() throws {
        let worried = try made(movie()) { Facing.choose("worried", of: self.use, face: $0) }
        XCTAssertEqual(worried, movie("expression = \"worried\"\n"))
        XCTAssertEqual(try read(worried).listing.expression, "worried")
        XCTAssertEqual(try made(worried) { Facing.choose("rest", of: self.use, face: $0) }, movie())
        XCTAssertEqual(try made(worried) { Facing.choose("sad", of: self.use, face: $0) }, movie("expression = \"sad\"\n"))
    }

    func testChoosingAnExpressionTakesOutTheFaceKeysItNowGives() throws {
        // `worried` gives sad brows and no gaze: the brows' key says nothing more, the mouth's still does.
        let text = movie("face = { brows = \"sad\", mouth = \"open\" }\n")
        XCTAssertEqual(try made(text) { Facing.choose("worried", of: self.use, face: $0) },
                       movie("face = { mouth = \"open\" }\nexpression = \"worried\"\n"))
        // Every key given: the table goes with its last key.
        XCTAssertEqual(try made(movie("face = { brows = \"sad\" }\n")) { Facing.choose("worried", of: self.use, face: $0) },
                       movie("expression = \"worried\"\n"))
        // A side's key that the expression gives goes; `unamused` looks aside, so that gaze goes too.
        XCTAssertEqual(try made(movie("face = { lid-right = \"shut\", gaze = [1, 0] }\n")) { Facing.choose("wink", of: self.use, face: $0) },
                       movie("face = { gaze = [1, 0] }\nexpression = \"wink\"\n"))
        XCTAssertEqual(try made(movie("face = { gaze = [1, 0] }\n")) { Facing.choose("unamused", of: self.use, face: $0) },
                       movie("expression = \"unamused\"\n"))
    }

    // MARK: A part

    func testAPartIsWrittenAsANameOrAsAnAmount() throws {
        let open = try made(movie()) { Facing.set("mouth", to: Facing.Value("open"), of: self.use, face: $0) }
        XCTAssertEqual(open, movie("face = { mouth = \"open\" }\n"))
        let part = try made(open) { Facing.set("mouth", to: Facing.Value("open", amount: 0.4), of: self.use, face: $0) }
        XCTAssertEqual(part, movie("face = { mouth = { to = \"open\", amount = 0.4 } }\n"))
        XCTAssertEqual(try made(part) { Facing.set("mouth", to: Facing.Value("open", amount: 0.75), of: self.use, face: $0) },
                       movie("face = { mouth = { to = \"open\", amount = 0.75 } }\n"))
        XCTAssertEqual(try made(part) { Facing.set("mouth", to: Facing.Value("frown"), of: self.use, face: $0) },
                       movie("face = { mouth = \"frown\" }\n"))
        // An amount is held to 0…1 and to hundredths.
        XCTAssertEqual(try made(open) { Facing.set("mouth", to: Facing.Value("open", amount: 0.333333), of: self.use, face: $0) },
                       movie("face = { mouth = { to = \"open\", amount = 0.33 } }\n"))
    }

    func testAPartSetToWhatTheExpressionGivesIsNotWritten() throws {
        // At rest the mouth is the smirk.
        XCTAssertEqual(try made(movie("face = { mouth = \"open\" }\n")) { Facing.set("mouth", to: Facing.Value("smirk"), of: self.use, face: $0) }, movie())
        XCTAssertEqual(try made(movie()) { Facing.set("mouth", to: Facing.Value("smirk"), of: self.use, face: $0) }, movie())
        let worried = movie("expression = \"worried\"\nface = { eyes = \"wide\", brows = \"knit\" }\n")
        XCTAssertEqual(try made(worried) { Facing.set("brows", to: Facing.Value("sad"), of: self.use, face: $0) },
                       movie("expression = \"worried\"\nface = { eyes = \"wide\" }\n"))
    }

    func testASecondKeyJoinsTheTable() throws {
        XCTAssertEqual(try made(movie("face = { mouth = \"open\" }\n")) { Facing.set("eyes", to: Facing.Value("wide"), of: self.use, face: $0) },
                       movie("face = { mouth = \"open\", eyes = \"wide\" }\n"))
    }

    // MARK: Sides

    func testUnlinkingWritesBothSidesAndLinkingWritesThePair() throws {
        let apart = try made(movie()) { Facing.unlink("lids", of: self.use, face: $0) }
        XCTAssertEqual(apart, movie("face = { lid-left = \"half\", lid-right = \"half\" }\n"))
        XCTAssertFalse(try family("lids", try read(apart).listing).linked)
        let winked = try made(apart) { Facing.set("lid-right", to: Facing.Value("shut"), of: self.use, face: $0) }
        XCTAssertEqual(winked, movie("face = { lid-left = \"half\", lid-right = \"shut\" }\n"))
        // Linked again, both take the left's, which is what rest gives: nothing is left to write.
        XCTAssertEqual(try made(winked) { Facing.link("lids", of: self.use, face: $0) }, movie())
        // The brows rest apart, so linking them writes the pair.
        let linked = try made(movie()) { Facing.link("brows", of: self.use, face: $0) }
        XCTAssertEqual(linked, movie("face = { brows = \"level\" }\n"))
        XCTAssertTrue(try family("brows", try read(linked).listing).linked)
        XCTAssertEqual(try made(linked) { Facing.unlink("brows", of: self.use, face: $0) },
                       movie("face = { brow-left = \"level\", brow-right = \"level\" }\n"))
    }

    func testASideSetToWhatItsPairGivesIsNotWritten() throws {
        let text = movie("face = { lids = \"shut\", lid-left = \"open\" }\n")
        XCTAssertEqual(try made(text) { Facing.set("lid-left", to: Facing.Value("shut"), of: self.use, face: $0) },
                       movie("face = { lids = \"shut\" }\n"))
    }

    // MARK: Gaze and head

    func testAGazeIsWrittenHeldToOneAndStraightAheadIsNot() throws {
        let aside = try made(movie()) { Facing.gaze([0.5, -0.25], of: self.use, face: $0) }
        XCTAssertEqual(aside, movie("face = { gaze = [0.5, -0.25] }\n"))
        XCTAssertEqual(try made(aside) { Facing.gaze([3, 4], of: self.use, face: $0) }, movie("face = { gaze = [0.6, 0.8] }\n"))
        XCTAssertEqual(try made(aside) { Facing.gaze([0, 0], of: self.use, face: $0) }, movie())
        // `unamused` looks aside itself: straight ahead is then a gaze to write.
        XCTAssertEqual(try made(movie("expression = \"unamused\"\n")) { Facing.gaze([0, 0], of: self.use, face: $0) },
                       movie("expression = \"unamused\"\nface = { gaze = [0, 0] }\n"))
    }

    func testAHeadTiltIsWrittenAndZeroTakesItOut() throws {
        let tilted = try made(movie()) { _ in Facing.tilt(-6, of: self.use) }
        XCTAssertEqual(tilted, movie("head = { tilt = -6 }\n"))
        XCTAssertEqual(try read(tilted).listing.tilt, -6)
        XCTAssertEqual(try made(tilted) { _ in Facing.tilt(4, of: self.use) }, movie("head = { tilt = 4 }\n"))
        XCTAssertEqual(try made(tilted) { _ in Facing.tilt(0, of: self.use) }, movie())
        // A `by` beside it stays, and its table with it.
        XCTAssertEqual(try made(movie("head = { tilt = -6, by = [0, 2] }\n")) { _ in Facing.tilt(0, of: self.use) },
                       movie("head = { by = [0, 2] }\n"))
    }

    // MARK: Undo

    /// An edit is made on a copy, so the step that undoes it holds the text it was made on.
    func testEachEditLeavesTheTextItWasMadeOnForUndo() throws {
        let text = movie("expression = \"smug\"\nface = { brow-left = \"raised\", mouth = { to = \"smile\", amount = 0.4 }, gaze = [1, 0] }\nhead = { tilt = -6 }\n")
        let edits: [(FaceListing) -> Edit] = [
            { Facing.choose("worried", of: self.use, face: $0) }, { Facing.set("mouth", to: Facing.Value("open"), of: self.use, face: $0) },
            { Facing.unlink("lids", of: self.use, face: $0) }, { Facing.link("brows", of: self.use, face: $0) },
            { Facing.gaze([0, 0], of: self.use, face: $0) }, { _ in Facing.tilt(0, of: self.use) },
        ]
        for edit in edits {
            let (file, face, _) = try read(text)
            let made = edit(face)
            let after = try Editing.preview(made, on: file)
            XCTAssertNotEqual(after.text, text, made.name)
            XCTAssertEqual(file.text, text, made.name)
            XCTAssertEqual(UndoStep(name: made.name, before: file.text, after: after.text).before, text)
        }
    }
}

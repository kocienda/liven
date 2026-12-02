import XCTest
@testable import LivenKit

/// The `states` form's entry read: its fields, each transition sorted into the move that places it, every slip noted
/// and left out, and a refusal only for an entry that leaves nothing to draw.
final class StatesFormReadTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// Tug's golden `states-diff-store.json`, rewritten as a Liven entry by rote, its keyed table left out.
    let diffStore = """
        [[diagram]]
        form = "states"
        title = "The diff store only shows a reply to the request it last sent"
        start = "idle"
        states = [
          { id = "idle", name = "idle", sub = "nothing asked for yet" },
          { id = "loading", name = "loading", sub = "one request in flight" },
          { id = "ready", name = "ready", sub = "a payload to show", tone = "good" },
          { id = "error", name = "error", sub = "a message, no payload", tone = "bad", under = "idle" },
        ]
        transitions = [
          { from = "idle", to = "loading", label = "requestDiff()" },
          { from = "loading", to = "ready", label = "the reply whose id matches", tone = "good" },
          { from = "ready", to = "loading", label = "Refresh: the old payload stays up meanwhile" },
          { from = "idle", to = "error", label = "asked with no connection", tone = "bad" },
          { from = "error", to = "loading", label = "asked again" },
        ]

        """

    func entry(_ text: String) throws -> Table {
        let values = try TOML.parse(text)
        return Table(try XCTUnwrap((values["diagram"] as? [Any])?.first as? [String: Any]), path: "diagram[0]")
    }

    func read(_ text: String) throws -> (StatesForm, [String]) {
        var notes: [String] = []
        let s = try StatesForm.read(try entry(text), notes: &notes)
        return (s, notes)
    }

    func refusal(_ text: String) -> String {
        do { _ = try read(text); return "" } catch { return "\(error)" }
    }

    func testTheDiffStoreReadsWithNothingNotedAndEachTransitionInItsMove() throws {
        let (s, notes) = try read(diffStore)
        XCTAssertEqual(notes, [])
        XCTAssertEqual(s.states.map(\.id), ["idle", "loading", "ready", "error"])
        XCTAssertEqual(s.states.map(\.sub), ["nothing asked for yet", "one request in flight", "a payload to show", "a message, no payload"])
        XCTAssertEqual(s.states.map(\.tone), [nil, nil, .good, .bad])
        XCTAssertEqual(s.states.map(\.under), [nil, nil, nil, 0])
        XCTAssertEqual(s.main, [0, 1, 2])
        XCTAssertEqual(s.start, 0)
        XCTAssertNil(s.orient)
        XCTAssertEqual(s.transitions.map(\.label), ["requestDiff()", "the reply whose id matches", "Refresh: the old payload stays up meanwhile",
                                                    "asked with no connection", "asked again"])
        XCTAssertEqual(s.transitions.map(\.tone), [nil, .good, nil, .bad, nil])
        XCTAssertEqual(s.moves, [.step, .step, .over, .drop, .back])
        XCTAssertEqual(s.transitions.map(\.path).last, "diagram[0].transitions[4]")
    }

    func testARiseASecondStepAndAnEndAreReadAsTugPlacesThem() throws {
        let (s, notes) = try read("""
            [[diagram]]
            form = "states"
            orient = "vertical"
            states = [
              { id = "a", name = "a" },
              { id = "b", name = "b", end = true },
              { id = "wait", name = "waiting", under = "b", tone = "caution" },
            ]
            transitions = [
              { from = "a", to = "b" },
              { from = "a", to = "b", dashed = true },
              { from = "b", to = "a" },
              { from = "b", to = "wait" },
              { from = "wait", to = "b" },
              { from = "wait", to = "a" },
            ]

            """)
        XCTAssertEqual(notes, [])
        XCTAssertEqual(s.orient, .vertical)
        XCTAssertEqual(s.states.map(\.end), [false, true, false])
        XCTAssertEqual(s.transitions.map(\.dashed), [false, true, false, false, false, false])
        XCTAssertEqual(s.moves, [.step, .over, .over, .drop, .rise, .back])
    }

    func testEverySlipIsNotedAndLeftOut() throws {
        let (s, notes) = try read("""
            [[diagram]]
            form = "states"
            orient = "diagonal"
            start = "nowhere"
            states = [
              { id = "a", name = "a", key = 1 },
              { id = "b", name = "b", tone = "green", end = "yes", sub = 3 },
              { id = "c" },
              { id = "a", name = "again" },
              { id = "d", name = "d", under = "ghost" },
              { id = "e", name = "e", under = "e" },
              { id = "f", name = "f", under = "a" },
              { id = "g", name = "g", under = "f" },
            ]
            transitions = [
              { from = "a", to = "zz" },
              { from = "a", to = "a" },
              { from = "b", to = "f" },
              { to = "b" },
              { from = "a", to = "b", colour = "red", dashed = 1 },
            ]

            """)
        XCTAssertEqual(s.states.map(\.id), ["a", "b", "a", "d", "e", "f", "g"])
        XCTAssertEqual(s.states.map(\.under), [nil, nil, nil, nil, nil, 0, nil])
        XCTAssertNil(s.orient)
        XCTAssertEqual(s.start, 0)
        XCTAssertEqual(s.states[1].tone, nil)
        XCTAssertEqual(s.states[1].end, false)
        XCTAssertNil(s.states[1].sub)
        XCTAssertEqual(s.transitions.count, 1)
        XCTAssertEqual(s.transitions[0].dashed, false)
        let expected = [
            "`diagram[0].states[0].key` is not a key of a state, so it is ignored",
            "`diagram[0].states[1].sub` must be a string, so it is left out",
            "`diagram[0].states[1].tone` is `green`: a tone is one of good, bad, caution, outside, so it is left out",
            "`diagram[0].states[1].end` must be true or false, so it is left out",
            "`diagram[0].states[2]` has no `name`: every state has both, so it is left out",
            "`diagram[0].states[3].id` is `a`, already the id of `diagram[0].states[0]`, which is the state a transition naming it reaches",
            "`diagram[0].states[4].under` is `ghost`, which no state's id is, so this state stands on the main line",
            "`diagram[0].states[5].under`: a state cannot hang beside itself, so it stands on the main line",
            "`diagram[0].states[7].under` is `f`, which hangs beside another state, and a side state hangs beside one on the main line, so this state stands on the main line",
            "`diagram[0].orient` is `diagonal`: it is one of horizontal and vertical, so it is left out and the layout chooses",
            "`diagram[0].start` is `nowhere`, which no state's id is, so it starts at the first state on the main line",
            "`diagram[0].transitions[0].to` is `zz`, which no state's id is, so this transition is dropped",
            "`diagram[0].transitions[1]`: a transition from a state to itself is not drawn, so it is dropped",
            "`diagram[0].transitions[2]`: a side state is reached only from the state it hangs beside, so it is dropped",
            "`diagram[0].transitions[3].from` is missing: a transition names the state it leaves, so it is dropped",
            "`diagram[0].transitions[4].colour` is not a key of a transition, so it is ignored",
            "`diagram[0].transitions[4].dashed` must be true or false, so it is left out",
        ]
        for line in expected { XCTAssertTrue(notes.contains(line), "missing: \(line)\nin: \(notes.joined(separator: "\n"))") }
        XCTAssertEqual(notes.count, expected.count, notes.joined(separator: "\n"))
    }

    func testASideStatesTransitionToAnotherSideStateIsDropped() throws {
        let (s, notes) = try read("""
            [[diagram]]
            form = "states"
            states = [{ id = "a", name = "a" }, { id = "b", name = "b" }, { id = "x", name = "x", under = "a" }, { id = "y", name = "y", under = "b" }]
            transitions = [{ from = "x", to = "y" }]

            """)
        XCTAssertEqual(s.transitions.count, 0)
        XCTAssertEqual(notes, ["`diagram[0].transitions[0]`: a side state's transitions go to the main line, so it is dropped"])
    }

    func testOnlyAnEntryWithNoStateIsRefused() throws {
        XCTAssertTrue(refusal("[[diagram]]\nform = \"states\"\n").contains("`diagram[0].states` is missing"))
        XCTAssertTrue(refusal("[[diagram]]\nform = \"states\"\nstates = []\n").contains("holds no state with an `id` and a `name`"))
        XCTAssertTrue(refusal("[[diagram]]\nform = \"states\"\nstates = [{ name = \"a\" }]\n").contains("holds no state"))
    }

    func testAStatesEntryLoadsInASceneWithItsSlipsNoted() throws {
        let url = package.appendingPathComponent("Examples/hello.toml")
        let text = "size = [1920, 1080]\n\n" + diffStore.replacingOccurrences(of: "form = \"states\"\n", with: "form = \"states\"\nsize = [1800, 900]\nat = [960, 540]\nlayers = []\n")
        let s = try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene)
        XCTAssertEqual(s.diagramNotes, ["`diagram[0].layers` is not a key of a diagram, so it is ignored"])
        let none = "size = [1080, 1920]\n\n[[diagram]]\nform = \"states\"\nsize = [960, 600]\nat = [540, 960]\n"
        do { _ = try loadDrawing(text: none, at: url); XCTFail("a states entry with no states loaded") } catch {
            XCTAssertTrue("\(error)".contains("`diagram[0].states` is missing"), "\(error)")
        }
    }
}

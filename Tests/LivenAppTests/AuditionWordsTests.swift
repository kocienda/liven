import Foundation
import LivenAppCore
import XCTest

/// The Audition as a movie's window offers it: the fourth editor of every movie's header, Window ▸ Audition on ⌘6, the
/// Cast's words for bringing members on, and the Keep or Discard questions.
final class AuditionWordsTests: XCTestCase {
    func testTheAuditionIsTheLastEditorOfEveryMovieAndNoneOfACastMembers() {
        XCTAssertEqual(WindowEditor.offered(isCastMember: false, shots: true), [.stage, .script, .storyboard, .audition])
        XCTAssertEqual(WindowEditor.offered(isCastMember: false, shots: false), [.stage, .script, .audition],
                       "a movie with no shots has no Storyboard, and still the Audition")
        XCTAssertEqual(WindowEditor.offered(isCastMember: true, shots: false), [])
        XCTAssertEqual(WindowEditor.offered(isCastMember: false, shots: true).map(\.title), ["Stage", "Script", "Storyboard", "Audition"])
        XCTAssertTrue(AuditionWords.offered(isCastMember: false))
        XCTAssertFalse(AuditionWords.offered(isCastMember: true))
    }

    func testTheAuditionIsAWindowPartAfterTheStoryboardOnSix() {
        XCTAssertEqual(WindowPart.audition.title, "Audition")
        XCTAssertEqual(WindowPart.audition.key, "6")
        XCTAssertEqual(WindowPart.allCases.firstIndex(of: .audition), WindowPart.allCases.firstIndex(of: .storyboard).map { $0 + 1 })
    }

    func testTheCastSaysHowManyComeOn() {
        XCTAssertEqual(AuditionWords.comeOn(count: 1), "Audition")
        XCTAssertEqual(AuditionWords.comeOn(count: 3), "Audition 3 Members")
        XCTAssertEqual(AuditionWords.comeOn(category: "Animals"), "Audition All Animals")
    }

    private func member(_ name: String, part: CastList.Entry.Part) -> Audition.Member {
        Audition.Member(name: name, part: part, file: URL(fileURLWithPath: "/m/props/\(name).toml"), before: "a", restore: "a")
    }

    func testTakingOffAChangedMemberAsksKeepOrDiscardAndSaysWhatAnExternalChangeReaches() {
        let own = AuditionWords.takingOff(member("crate", part: .scene))
        XCTAssertEqual(own.buttons, ["Keep", "Discard", "Cancel"])
        XCTAssertTrue(own.message.contains("\u{201C}crate\u{201D}"))
        XCTAssertFalse(own.info.contains("every movie"))
        XCTAssertTrue(AuditionWords.takingOff(member("lamp", part: .shared)).info.contains("in every movie that uses it"))
    }

    func testClosingWithChangedMembersAsksKeepAllOrDiscardAllNamingThem() {
        let one = AuditionWords.closing([member("crate", part: .scene)])
        XCTAssertEqual(one.buttons, ["Keep All", "Discard All", "Cancel"])
        XCTAssertEqual(one.message, "Keep the changes to \u{201C}crate\u{201D}?")
        let three = AuditionWords.closing([member("crate", part: .scene), member("lamp", part: .shared), member("cat", part: .builtIn)])
        XCTAssertEqual(three.message, "Keep the changes to 3 members on audition?")
        XCTAssertTrue(three.info.hasPrefix("\u{201C}crate\u{201D}, \u{201C}lamp\u{201D} and \u{201C}cat\u{201D} have changed"), three.info)
    }

    func testAHalfIsCaptionedBeforeNowOrBoth() {
        XCTAssertEqual(AuditionWords.half(before: true, changed: true), "Before")
        XCTAssertEqual(AuditionWords.half(before: false, changed: true), "Now")
        XCTAssertEqual(AuditionWords.half(before: false, changed: false), "Before and Now")
    }
}

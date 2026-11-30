import XCTest
import LivenKit
@testable import LivenAppCore

/// The Cast panel lists a part's members by name or in groups by category, less what a search leaves out.
final class CastListingTests: XCTestCase {
    func listed(_ name: String, _ category: String, note: String? = nil, kind: CastMember.Kind = .castMember) -> CastListing.Listed {
        CastListing.Listed(member: CastMember(name: name, kind: kind, file: URL(fileURLWithPath: "/cast/\(name).toml")), note: note, category: category)
    }

    var members: [CastListing.Listed] {
        [listed("robot", "tech"), listed("girl", "people", note: "a standing girl"), listed("cat", "animals", note: "a seated cat"),
         listed("arrow", "signs"), listed("Zebra", "other"), listed("grandma", "people"), listed("grandpa", "people"),
         listed("logo", "pictures", kind: .picture), listed("my-badge", "vehicles"), listed("lock", "things"), listed("tree", "plants")]
    }

    func names(_ groups: [CastListing.Group]) -> [[String]] { groups.map { $0.members.map(\.member.name) } }

    func testByNameIsOneRunInAlphabeticalOrder() {
        let groups = CastListing.groups(members, arrangement: .name)
        XCTAssertEqual(groups.map(\.title), [nil])
        XCTAssertEqual(names(groups), [["arrow", "cat", "girl", "grandma", "grandpa", "lock", "logo", "my-badge", "robot", "tree", "Zebra"]])
    }

    func testByCategoryIsTheTaxonomyThenACastMembersOwnThenOtherPicturesAndFonts() {
        let groups = CastListing.groups(members, arrangement: .category)
        XCTAssertEqual(groups.map(\.title), ["People", "Animals", "Things", "Tech", "Signs", "Plants", "Vehicles", "Other", "Pictures"])
        XCTAssertEqual(names(groups).first, ["girl", "grandma", "grandpa"])
    }

    func testASearchKeepsWhatItFindsWithNamesThatStartWithItFirst() {
        XCTAssertEqual(names(CastListing.groups(members, arrangement: .name, search: "gr")), [["grandma", "grandpa"]])
        // A name that starts with it, then a name that holds it, then one found by its note or its category.
        let found = [listed("scatter", "other"), listed("dog", "animals", note: "chases a cat"), listed("cat", "animals")]
        XCTAssertEqual(names(CastListing.groups(found, arrangement: .name, search: "CAT")), [["cat", "scatter", "dog"]])
        XCTAssertEqual(names(CastListing.groups(members, arrangement: .name, search: "people")), [["girl", "grandma", "grandpa"]])
        XCTAssertEqual(names(CastListing.groups(members, arrangement: .name, search: "standing gi")), [["girl"]])
        XCTAssertEqual(CastListing.groups(members, arrangement: .category, search: "gra").map(\.title), ["People"])
        XCTAssertEqual(CastListing.groups(members, arrangement: .category, search: "xyzzy"), [])
    }

    /// Every member of the three carried casts names one of the taxonomy's categories.
    func testEveryBuiltInMemberNamesACategoryOfTheTaxonomy() throws {
        for style in ["default", "tooled", "neomod"] {
            let folder = try XCTUnwrap(StyleCast.of(look: style, styles: nil).folders.first { $0.name == style }, style)
            let members = folder.members.compactMap { name in folder.member(name).map { CastMember(name: name, kind: .castMember, file: $0) } }
            XCTAssertFalse(members.isEmpty, style)
            for one in CastListing.read(members) {
                XCTAssertTrue(CastListing.categories.contains(one.category), "\(style)/\(one.member.name): \(one.category)")
            }
            let people = CastListing.groups(CastListing.read(members), arrangement: .category).first
            XCTAssertEqual(people?.title, "People")
            XCTAssertEqual(people?.members.count, 20, style)
        }
    }

    func testACastMembersCategoryIsOneWordInQuotes() {
        XCTAssertEqual(try CastMemberFile(name: "p", text: "category = \"people\"\n").category, "people")
        XCTAssertNil(try CastMemberFile(name: "p", text: "about = \"a thing\"\n").category)
        XCTAssertThrowsError(try CastMemberFile(name: "p", text: "category = 3\n")) { XCTAssertTrue("\($0)".contains("`category`")) }
    }
}

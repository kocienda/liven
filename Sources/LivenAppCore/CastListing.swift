// How the Cast panel lists a part's members: in one run by name, or in groups by category, and in either less the
// members a search leaves out.
//
// A cast member says its category with a top-level `category`, one word; the built-in cast's are `people`, `animals`,
// `things`, `tech`, `signs` and `plants`, which come first in that order. Any other word a cast member writes is a group of its own
// after them, by name; a cast member that writes none is under Other, and pictures and fonts are each a group at the end.
//
// A search is what is typed, word by word: a member stays where each word is found in its name, its category or its
// note, whatever the case. Members whose name starts with what is typed come first, then those whose name holds it,
// then those found by category or note alone, by name within each.

import Foundation
import LivenKit

public enum CastListing {
    /// How a part's members are arranged.
    public enum Arrangement: String, CaseIterable, Sendable {
        case name, category

        public var title: String {
            switch self {
            case .name: return "By Name"
            case .category: return "By Category"
            }
        }
    }

    /// The arrangement the panel was last left in, kept in the defaults; by name where none was chosen.
    public static var arrangement: Arrangement {
        get { UserDefaults.standard.string(forKey: "CastArrangement").flatMap(Arrangement.init(rawValue:)) ?? .name }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "CastArrangement") }
    }

    /// The built-in cast's categories, in the order their groups are listed.
    public static let categories = CastSheet.categories
    /// The groups of the members that name no category: a cast member's, a picture's and a font's.
    public static let other = "other", pictures = "pictures", fonts = "fonts"

    /// A member as listed: with its note and its category, each read once from its file.
    public struct Listed: Equatable {
        public let member: CastMember
        public let note: String?
        /// The group it is listed in: a cast member's `category` in small letters, `other` for a cast member with none, and
        /// `pictures` or `fonts`.
        public let category: String

        public init(member: CastMember, note: String?, category: String) {
            self.member = member
            self.note = note
            self.category = category
        }
    }

    /// One group of a part: its title, nil for the one run a part is by name, and its members in order.
    public struct Group: Equatable {
        public let title: String?
        public let members: [Listed]
    }

    /// The members read for listing: a cast member's note and category from one reading of its file.
    public static func read(_ members: [CastMember]) -> [Listed] {
        members.map { member in
            switch member.kind {
            case .castMember:
                let castMember = try? CastMemberFile(contentsOf: member.file)
                let category = castMember?.category.map { $0.trimmingCharacters(in: .whitespaces).lowercased() }.flatMap { $0.isEmpty ? nil : $0 }
                return Listed(member: member, note: castMember?.about.flatMap(Cast.tidy), category: category ?? other)
            case .picture: return Listed(member: member, note: member.note, category: pictures)
            case .font: return Listed(member: member, note: member.note, category: fonts)
            }
        }
    }

    /// A category's title, as its group's head shows it: `people` is People.
    public static func title(of category: String) -> String {
        category.prefix(1).uppercased() + category.dropFirst()
    }

    /// The words of a search: what was typed, cut at spaces, in small letters.
    static func words(_ search: String) -> [String] {
        search.lowercased().split(whereSeparator: { $0.isWhitespace }).map(String.init)
    }

    /// How well a member answers a search: 0 where its name starts with what was typed, 1 where its name holds every
    /// word, 2 where each word is in its name, its category or its note; nil where a word is in none of them. Every
    /// member answers an empty search, as 0.
    public static func rank(_ listed: Listed, for search: String) -> Int? {
        let words = words(search)
        guard !words.isEmpty else { return 0 }
        let name = listed.member.name.lowercased()
        if name.hasPrefix(words.joined(separator: " ")) || name.hasPrefix(words.joined(separator: "-")) { return 0 }
        if words.allSatisfy(name.contains) { return 1 }
        let note = listed.note?.lowercased() ?? ""
        return words.allSatisfy { name.contains($0) || listed.category.contains($0) || note.contains($0) } ? 2 : nil
    }

    /// A part's members as the panel lists them: those `search` leaves, by how well they answer it and then by name,
    /// in one untitled group by name or in a titled group for each category that has any. No group where none is left.
    public static func groups(_ members: [Listed], arrangement: Arrangement, search: String = "") -> [Group] {
        let kept = members.compactMap { listed in rank(listed, for: search).map { (listed, $0) } }
            .sorted { a, b in
                if a.1 != b.1 { return a.1 < b.1 }
                let order = a.0.member.name.localizedStandardCompare(b.0.member.name)
                return order == .orderedSame ? a.0.member.kind.rawValue < b.0.member.kind.rawValue : order == .orderedAscending
            }
            .map(\.0)
        guard !kept.isEmpty else { return [] }
        guard arrangement == .category else { return [Group(title: nil, members: kept)] }
        let last = [other, pictures, fonts]
        let own = Set(kept.map(\.category)).subtracting(categories).subtracting(last).sorted()
        return (categories + own + last).compactMap { category in
            let members = kept.filter { $0.category == category }
            return members.isEmpty ? nil : Group(title: title(of: category), members: members)
        }
    }
}

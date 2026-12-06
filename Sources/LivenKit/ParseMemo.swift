import Foundation
import os

extension Bingo {
    /// The formulas the process has parsed, by their text and the two things a parse reads beside it, whether the
    /// file defines its own `sum` and whether `$name` is a hole: so a formula kept again, as every use of a cast member
    /// keeps each of its formulas, is parsed once. A parse reads nothing else, and an `Expression` is never changed
    /// once made, so the tree kept is the tree a parse gives. A text that fails to parse is not kept, and is parsed
    /// again to give its refusal. Striped as the symbol table is, so the load's workers seldom wait on one another,
    /// and each stripe emptied when it grows past its share of `ParseMemo.limit`, so the memo never outgrows a load.
    final class ParseMemo: @unchecked Sendable {
        struct Key: Hashable {
            let text: String
            let ownSum: Bool
            let template: Bool
            let hash: Int
            static func == (a: Key, b: Key) -> Bool {
                a.hash == b.hash && a.ownSum == b.ownSum && a.template == b.template && a.text == b.text
            }
            func hash(into hasher: inout Hasher) { hasher.combine(hash) }
        }
        static let count = 16
        /// How many parsed formulas the memo holds at most, across its stripes.
        static let limit = 200_000
        private let stripes: [OSAllocatedUnfairLock<[Key: Expression]>] = (0 ..< count).map { _ in OSAllocatedUnfairLock(initialState: [:]) }

        static let shared = ParseMemo()

        func expression(_ text: String, ownSum: Bool, template: Bool, parse: () throws -> Expression) rethrows -> Expression {
            let key = Key(text: text, ownSum: ownSum, template: template, hash: text.hashValue)
            let n = Int(UInt(bitPattern: key.hash) % UInt(ParseMemo.count))
            if let found = stripes[n].withLockUnchecked({ $0[key] }) { return found }
            let made = try parse()
            stripes[n].withLockUnchecked { kept in
                if kept.count >= ParseMemo.limit / ParseMemo.count { kept.removeAll(keepingCapacity: true) }
                kept[key] = made
            }
            return made
        }
    }
}

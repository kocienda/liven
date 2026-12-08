// An anchor for an app that knows nothing of Liven: an Accessibility query.
//
// A shoot file writes it as a table under `[anchors]`:
//
//     [anchors.save]
//     role = "button"                              # an Accessibility role, `button` read as `AXButton`
//     title = "Save"                               # and at most one each of `title`, `description`, `identifier` and `value`
//     path = [{ role = "toolbar" }]                # the steps from the window down to it, each found beneath the last
//
// Each step is found depth first, in the order the app lists its children, beneath the element the step before it
// found, the first being found beneath the window. The anchor's rect is the last element's frame in window points.

import Foundation

/// An Accessibility query: the steps from a window down to one element, the last the anchor itself.
public struct AnchorQuery: Equatable, Sendable {
    /// One step: a role and what of the element's title, description, identifier and value must match. A control with
    /// no title of its own, a toolbar's checkbox, is usually named by its description, the words a screen reader says.
    public struct Step: Equatable, Sendable {
        /// The role as Accessibility names it, `AXButton`.
        public var role: String
        public var title: String?
        public var identifier: String?
        public var value: String?
        public var description: String?

        public init(role: String, title: String? = nil, identifier: String? = nil, value: String? = nil,
                    description: String? = nil) {
            self.role = AnchorQuery.role(role)
            self.title = title
            self.identifier = identifier
            self.value = value
            self.description = description
        }

        /// Whether an element with these attributes is this step's: its role, and each match the step gives.
        public func matches(role: String?, title: String?, identifier: String?, value: String?,
                            description: String? = nil) -> Bool {
            guard role == self.role else { return false }
            if let wanted = self.title, wanted != title { return false }
            if let wanted = self.description, wanted != description { return false }
            if let wanted = self.identifier, wanted != identifier { return false }
            if let wanted = self.value, wanted != value { return false }
            return true
        }

        var raw: [String: Any] {
            var raw: [String: Any] = ["role": role]
            if let title { raw["title"] = title }
            if let description { raw["description"] = description }
            if let identifier { raw["identifier"] = identifier }
            if let value { raw["value"] = value }
            return raw
        }

        /// The step as a shoot file's reader would say it: `AXButton "Save"`.
        public var text: String {
            var words = [role]
            if let title { words.append("\"\(title)\"") }
            if let description { words.append("(\(description))") }
            if let identifier { words.append("#\(identifier)") }
            if let value { words.append("=\"\(value)\"") }
            return words.joined(separator: " ")
        }
    }

    /// The steps, the anchor's own last.
    public var steps: [Step]

    public init(steps: [Step]) {
        self.steps = steps
    }

    /// The keys a step's table may hold.
    public static let stepKeys: Set<String> = ["role", "title", "description", "identifier", "value"]

    /// A role as Accessibility names it: `AXButton` as written, and `button` or `menuItem` given the `AX` prefix with its
    /// first letter raised.
    public static func role(_ written: String) -> String {
        if written.hasPrefix("AX") { return written }
        guard let first = written.first else { return written }
        return "AX" + first.uppercased() + written.dropFirst()
    }

    /// Reads one step's table, answering each problem as `(key, what)`; nil where it cannot be a step.
    public static func step(_ table: [String: Any]) -> (Step?, [(String, String)]) {
        var problems: [(String, String)] = []
        for key in table.keys.sorted() where !stepKeys.contains(key) {
            problems.append((key, "is not a key an anchor query has"))
        }
        var strings: [String: String] = [:]
        for key in stepKeys {
            guard let value = table[key] else { continue }
            guard let string = value as? String, !string.isEmpty else {
                problems.append((key, "should be a string that is not empty"))
                continue
            }
            if key == "role", string.contains(where: { $0.isWhitespace }) {
                problems.append((key, "should be one word, an Accessibility role such as \"button\" or \"AXButton\""))
                continue
            }
            strings[key] = string
        }
        guard table["role"] != nil else {
            problems.append(("role", "is missing: the Accessibility role of the element, such as \"button\""))
            return (nil, problems)
        }
        guard let role = strings["role"], problems.isEmpty else { return (nil, problems) }
        return (Step(role: role, title: strings["title"], identifier: strings["identifier"], value: strings["value"],
                     description: strings["description"]), problems)
    }

    /// Reads an anchor's table: its own step and the `path` of steps above it, answering each problem as `(key, what)`
    /// with the key's place inside the table.
    public static func read(_ table: [String: Any]) -> (AnchorQuery?, [(String, String)]) {
        var own = table
        let path = own.removeValue(forKey: "path")
        var problems: [(String, String)] = []
        var steps: [Step] = []
        if let path {
            if let list = path as? [[String: Any]], !list.isEmpty {
                for (index, entry) in list.enumerated() {
                    let (step, found) = Self.step(entry)
                    problems += found.map { ("path[\(index)].\($0.0)", $0.1) }
                    if let step { steps.append(step) }
                }
            } else {
                problems.append(("path", "should be a list of tables, each with a `role`"))
            }
        }
        let (step, found) = Self.step(own)
        problems += found
        guard let step, problems.isEmpty else { return (nil, problems) }
        return (AnchorQuery(steps: steps + [step]), [])
    }

    /// The query as the string `locate` is sent: JSON of `{steps: [...]}`, keys sorted.
    public var anchor: String {
        let object: [String: Any] = ["steps": steps.map(\.raw)]
        let data = (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])) ?? Data()
        return String(decoding: data, as: UTF8.self)
    }

    /// The query an anchor string holds, nil where it is not one `anchor` wrote.
    public init?(anchor: String) {
        guard let object = try? JSONSerialization.jsonObject(with: Data(anchor.utf8)) as? [String: Any],
              let list = object["steps"] as? [[String: Any]], !list.isEmpty else { return nil }
        var steps: [Step] = []
        for entry in list {
            guard let step = Self.step(entry).0 else { return nil }
            steps.append(step)
        }
        self.init(steps: steps)
    }

    /// The query as a reader would say it, its steps joined by ` > `.
    public var text: String { steps.map(\.text).joined(separator: " > ") }
}

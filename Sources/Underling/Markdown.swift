// A reply's markdown as blocks: Foundation's parser, read into the blocks Underling draws, with what changed between two
// readings of a growing text.
//
// The parser is `AttributedString(markdown:)`, which marks block structure with presentation intents. It is fed the
// whole reply each time it grows: tried on a reply cut at every character, it never failed, every block but the last
// two read the same at every later cut, a fence still open read as code to the end, a table's header line read as a
// paragraph until its delimiter row arrived, and a row begun after a table stood apart until its first cell did. So
// the blocks are found from its intents, and a growing reply rebuilds only the blocks whose content moved, which is
// the last one or two.
import Foundation

/// One block of a reply, as drawn: a paragraph, a heading, a list, a quote, a rule, a table or a code fence.
public struct MarkdownBlock: Equatable {
    public enum Kind: Equatable {
        case paragraph
        case heading(Int)
        case list(ordered: Bool)
        case quote
        case rule
        case table
        case code(language: String?)
    }

    public var kind: Kind
    /// The block's words as the parser gave them, its intents kept.
    public var content: AttributedString

    public init(kind: Kind, content: AttributedString) {
        self.kind = kind
        self.content = content
    }

    /// The block's characters, without its markup.
    public var plain: String { String(content.characters) }
}

/// One line of a block as drawn: an item's marker, its depth in its lists, and its words with their inline marks.
public struct MarkdownLine: Equatable {
    /// "•", "◦", "▪" or "3." on an item's first line; nil on a line that continues one, or outside a list.
    public var marker: String?
    /// How many lists deep the line is; 0 outside a list.
    public var depth: Int
    /// The heading's level, when the line is one.
    public var heading: Int?
    public var quoted: Bool
    public var code: Bool
    public var content: AttributedString

    public init(marker: String? = nil, depth: Int = 0, heading: Int? = nil, quoted: Bool = false, code: Bool = false,
                content: AttributedString) {
        self.marker = marker
        self.depth = depth
        self.heading = heading
        self.quoted = quoted
        self.code = code
        self.content = content
    }
}

/// A table's cells, row by row, with each column's alignment.
public struct MarkdownTable: Equatable {
    public enum Alignment: Equatable { case leading, center, trailing }

    public var alignments: [Alignment]
    public var header: [AttributedString]
    public var rows: [[AttributedString]]

    /// How many columns the widest row has.
    public var columns: Int { ([alignments.count, header.count] + rows.map(\.count)).max() ?? 0 }
}

public enum UnderlingMarkdown {
    private static let options = AttributedString.MarkdownParsingOptions(
        allowsExtendedAttributes: false, interpretedSyntax: .full, failurePolicy: .returnPartiallyParsedIfPossible)

    /// The text as Foundation reads it; the text unmarked when it cannot be read at all.
    public static func parse(_ text: String) -> AttributedString {
        (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }

    /// The text's blocks in order. A block is every run under one outermost intent; a run under none is a
    /// paragraph of its own.
    public static func blocks(_ text: String) -> [MarkdownBlock] {
        let parsed = parse(text)
        var blocks: [MarkdownBlock] = []
        var current: Int?
        for (intent, range) in parsed.runs[\.presentationIntent] {
            let slice = AttributedString(parsed[range])
            guard let outer = intent?.components.last else {
                blocks.append(MarkdownBlock(kind: .paragraph, content: slice))
                current = nil
                continue
            }
            if outer.identity == current, let last = blocks.indices.last {
                blocks[last].content.append(slice)
            } else {
                blocks.append(MarkdownBlock(kind: kind(of: outer.kind), content: slice))
                current = outer.identity
            }
        }
        return blocks.map(renumbered)
    }

    /// The block with its intents numbered from 1 in the order they appear in it. The parser numbers intents across
    /// the whole text, and a number can shift as more text arrives, so a block is compared by its own numbering.
    private static func renumbered(_ block: MarkdownBlock) -> MarkdownBlock {
        var block = block
        var numbers: [Int: Int] = [:]
        for (intent, range) in block.content.runs[\.presentationIntent] {
            guard let intent else { continue }
            var rebuilt: PresentationIntent?
            for component in intent.components.reversed() {
                let number = numbers[component.identity] ?? (numbers.count + 1)
                numbers[component.identity] = number
                rebuilt = PresentationIntent(component.kind, identity: number, parent: rebuilt)
            }
            block.content[range].presentationIntent = rebuilt
        }
        return block
    }

    /// The blocks of `new` to build again: each whose place in `old` held something else, or nothing. Blocks of
    /// `old` past the end of `new` are gone.
    public static func changed(from old: [MarkdownBlock], to new: [MarkdownBlock]) -> [Int] {
        new.indices.filter { $0 >= old.count || old[$0] != new[$0] }
    }

    /// A text block's lines: a paragraph, a heading, a list or a quote, each paragraph inside it a line, an item's
    /// first line carrying its marker.
    public static func lines(_ block: MarkdownBlock) -> [MarkdownLine] {
        var lines: [MarkdownLine] = []
        var current: Int?
        var markedItems = Set<Int>()
        for (intent, range) in block.content.runs[\.presentationIntent] {
            let slice = AttributedString(block.content[range])
            let components = intent?.components ?? []
            let paragraph = components.first?.identity
            if paragraph == current, paragraph != nil, let last = lines.indices.last {
                lines[last].content.append(slice)
                continue
            }
            current = paragraph
            var line = MarkdownLine(content: slice)
            var depth = 0
            for (index, component) in components.enumerated() {
                switch component.kind {
                case .listItem: depth += 1
                case .blockQuote: line.quoted = true
                case .header(let level) where index == 0: line.heading = level
                case .codeBlock where index == 0: line.code = true
                default: break
                }
            }
            line.depth = depth
            // The marker belongs to the innermost item, on the first line it has.
            if let at = components.firstIndex(where: { if case .listItem = $0.kind { true } else { false } }),
               case .listItem(let ordinal) = components[at].kind, !markedItems.contains(components[at].identity) {
                markedItems.insert(components[at].identity)
                let ordered = components.indices.contains(at + 1) && components[at + 1].kind == .orderedList
                line.marker = ordered ? "\(ordinal)." : bullet(depth)
            }
            lines.append(line)
        }
        return lines
    }

    /// A table block's cells.
    public static func table(_ block: MarkdownBlock) -> MarkdownTable {
        var table = MarkdownTable(alignments: [], header: [], rows: [])
        var rowIDs: [Int] = []
        var cellIDs: [Int: [Int]] = [:]
        for (intent, range) in block.content.runs[\.presentationIntent] {
            let slice = AttributedString(block.content[range])
            let components = intent?.components ?? []
            for component in components {
                if case .table(let columns) = component.kind, table.alignments.isEmpty {
                    table.alignments = columns.map { column in
                        switch column.alignment {
                        case .center: return .center
                        case .right: return .trailing
                        default: return .leading
                        }
                    }
                }
            }
            guard let cell = components.first(where: { if case .tableCell = $0.kind { true } else { false } }),
                  let row = components.first(where: { component in
                      switch component.kind {
                      case .tableHeaderRow, .tableRow: return true
                      default: return false
                      }
                  }) else { continue }
            let header = row.kind == .tableHeaderRow
            if !header, !rowIDs.contains(row.identity) {
                rowIDs.append(row.identity)
                table.rows.append([])
            }
            var cells = cellIDs[row.identity, default: []]
            if let column = cells.firstIndex(of: cell.identity) {
                if header { table.header[column].append(slice) } else { table.rows[table.rows.count - 1][column].append(slice) }
            } else {
                cells.append(cell.identity)
                if header { table.header.append(slice) } else { table.rows[table.rows.count - 1].append(slice) }
            }
            cellIDs[row.identity] = cells
        }
        return table
    }

    /// A code block's text, without the newline the parser ends it with.
    public static func code(_ block: MarkdownBlock) -> String {
        var text = block.plain
        if text.hasSuffix("\n") { text.removeLast() }
        return text
    }

    private static func bullet(_ depth: Int) -> String {
        ["\u{2022}", "\u{25E6}", "\u{25AA}"][max(0, depth - 1) % 3]
    }

    private static func kind(of kind: PresentationIntent.Kind) -> MarkdownBlock.Kind {
        switch kind {
        case .header(let level): return .heading(level)
        case .orderedList: return .list(ordered: true)
        case .unorderedList: return .list(ordered: false)
        case .blockQuote: return .quote
        case .thematicBreak: return .rule
        case .table: return .table
        case .codeBlock(let language): return .code(language: language.flatMap { $0.isEmpty ? nil : $0 })
        default: return .paragraph
        }
    }
}

/// When a view may next rebuild, so that a text growing many times a frame is rebuilt at most once a frame.
public struct FrameGate {
    public var interval: TimeInterval
    /// When the last rebuild ran.
    public private(set) var last: Date?

    public init(interval: TimeInterval = 1.0 / 60.0) {
        self.interval = interval
    }

    /// How long to wait, from `now`, before the next rebuild: none when a frame has passed since the last.
    public func delay(at now: Date) -> TimeInterval {
        guard let last else { return 0 }
        return max(0, interval - now.timeIntervalSince(last))
    }

    /// Records a rebuild run at `now`.
    public mutating func ran(at now: Date) {
        last = now
    }
}
